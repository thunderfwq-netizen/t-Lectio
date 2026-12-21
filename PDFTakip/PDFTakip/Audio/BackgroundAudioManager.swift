import Foundation
import AVFAudio

enum AudioEngineError: LocalizedError {
    case microphonePermissionDenied
    case sessionActivationFailed(String)
    case invalidInputFormat
    case engineStartFailed(String)

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Mikrofon izni verilmedi. Lütfen iPhone Ayarlar > t'Lectio bölümünden mikrofon erişimini açın."
        case .sessionActivationFailed(let detail):
            return "Ses oturumu başlatılamadı: \(detail)"
        case .invalidInputFormat:
            return "Mikrofon ses girişi algılanamadı."
        case .engineStartFailed(let detail):
            return "AVAudioEngine başlatılamadı: \(detail)"
        }
    }
}

/// Ekran kilitliyken veya uygulama arka plandayken AVAudioEngine'i kesintisiz canlı tutan ses yöneticisi.
final class BackgroundAudioManager {
    private var audioEngine = AVAudioEngine()
    private let dspProcessor = ClassroomAudioProcessor()
    private let lock = NSRecursiveLock()

    private var bufferHandler: ((AVAudioPCMBuffer, AVAudioFormat) -> Void)?
    private var levelHandler: ((Float) -> Void)?
    private var interruptionBeganHandler: (() -> Void)?
    private var interruptionEndedHandler: (() -> Void)?
    var errorHandler: ((String) -> Void)?
    private var isRunning = false
    private var isTapInstalled = false
    private var sensitivityProfile: ClassroomSensitivityProfile = .ultraDistant
    private var hardwareNoiseSuppression = false
    private var lastLevelEmitTime: CFAbsoluteTime = 0

    init() {
        registerNotifications()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        stopEngine()
    }

    var hasMicrophonePermission: Bool {
        AVAudioApplication.shared.recordPermission == .granted
    }

    func requestMicrophonePermission() async -> Bool {
        if hasMicrophonePermission { return true }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Uygulama ön plandayken "Başlat" butonuna dokunulduğunda çağrılır.
    func startEngine(
        sensitivityProfile: ClassroomSensitivityProfile = .ultraDistant,
        hardwareNoiseSuppression: Bool = false,
        onBuffer: @escaping (AVAudioPCMBuffer, AVAudioFormat) -> Void,
        onAudioLevel: @escaping (Float) -> Void = { _ in },
        onInterruptionBegan: @escaping () -> Void,
        onInterruptionEnded: @escaping () -> Void
    ) throws {
        lock.lock()
        self.sensitivityProfile = sensitivityProfile
        self.hardwareNoiseSuppression = hardwareNoiseSuppression
        self.bufferHandler = onBuffer
        self.levelHandler = onAudioLevel
        self.interruptionBeganHandler = onInterruptionBegan
        self.interruptionEndedHandler = onInterruptionEnded
        lock.unlock()

        dspProcessor.reset()
        try configureAudioSession()
        try installTapAndStart()
    }

    func stopEngine(deactivateSession: Bool = true) {
        lock.lock()
        isRunning = false
        bufferHandler = nil
        levelHandler = nil
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        lock.unlock()

        if deactivateSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        lock.lock()
        let profile = sensitivityProfile
        let hwVP = hardwareNoiseSuppression
        lock.unlock()

        let isClassroom = (profile != .closeRange)
        do {
            let preferredMode: AVAudioSession.Mode = hwVP ? .voiceChat : (isClassroom ? .videoRecording : .measurement)
            try session.setCategory(
                .playAndRecord,
                mode: preferredMode,
                options: [.mixWithOthers, .allowBluetooth, .defaultToSpeaker]
            )
            try session.setPreferredIOBufferDuration(0.01)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            if isClassroom && session.isInputGainSettable {
                try? session.setInputGain(1.0)
            }
        } catch {
            throw AudioEngineError.sessionActivationFailed(error.localizedDescription)
        }
    }

    private func installTapAndStart() throws {
        lock.lock()
        defer { lock.unlock() }

        let inputNode = audioEngine.inputNode
        if isTapInstalled {
            inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }

        let hwVP = hardwareNoiseSuppression
        if inputNode.isVoiceProcessingEnabled != hwVP {
            if audioEngine.isRunning {
                audioEngine.stop()
            }
            try? inputNode.setVoiceProcessingEnabled(hwVP)
        }

        // VPIO değişikliği ses biçimini değiştirebileceği için format her zaman sonra okunur
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioEngineError.invalidInputFormat
        }

        inputNode.installTap(onBus: 0, bufferSize: 512, format: format) { [weak self] buffer, _ in
            guard let self = self else { return }
            self.lock.lock()
            let handler = self.bufferHandler
            let levelCb = self.levelHandler
            let profile = self.sensitivityProfile
            self.lock.unlock()

            let level = self.dspProcessor.processInPlace(buffer, sampleRate: format.sampleRate, profile: profile)
            let now = CFAbsoluteTimeGetCurrent()
            if now - self.lastLevelEmitTime >= 0.08 {
                self.lastLevelEmitTime = now
                levelCb?(level)
            }
            handler?(buffer, format)
        }
        isTapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRunning = true
        } catch {
            if isTapInstalled {
                audioEngine.inputNode.removeTap(onBus: 0)
                isTapInstalled = false
            }
            throw AudioEngineError.engineStartFailed(error.localizedDescription)
        }
    }

    // MARK: - Kesinti, Rota Değişimi ve Medya Servisi Sıfırlama Yönetimi
    private func registerNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteChange(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMediaServicesReset(_:)),
            name: AVAudioSession.mediaServicesWereResetNotification,
            object: AVAudioSession.sharedInstance()
        )
    }

    private func rebuildAndRestartEngine(recreateEngine: Bool) throws {
        lock.lock()
        defer { lock.unlock() }
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.reset()
        if recreateEngine {
            audioEngine = AVAudioEngine()
        }
        dspProcessor.reset()
        try configureAudioSession()
        try installTapAndStart()
    }

    @objc private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            lock.lock()
            if audioEngine.isRunning {
                audioEngine.pause()
            }
            let cb = interruptionBeganHandler
            lock.unlock()
            cb?()

        case .ended:
            lock.lock()
            let shouldBeRunning = isRunning
            let cb = interruptionEndedHandler
            lock.unlock()

            guard shouldBeRunning else { return }

            do {
                try rebuildAndRestartEngine(recreateEngine: false)
                cb?()
            } catch {
                // Telefon/Siri oturumu birkaç yüz ms geç kapanırsa tek seferlik güvenli yeniden deneme
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                    guard let self else { return }
                    self.lock.lock()
                    let stillRunning = self.isRunning
                    let retryCb = self.interruptionEndedHandler
                    let errCb = self.errorHandler
                    self.lock.unlock()
                    guard stillRunning else { return }
                    do {
                        try self.rebuildAndRestartEngine(recreateEngine: false)
                        retryCb?()
                    } catch {
                        self.lock.lock()
                        self.isRunning = false
                        self.lock.unlock()
                        errCb?("Ses kesintisi sonrası mikrofon yeniden başlatılamadı: \(error.localizedDescription)")
                    }
                }
            }

        @unknown default:
            break
        }
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        lock.lock()
        let shouldBeRunning = isRunning
        lock.unlock()
        guard shouldBeRunning else { return }

        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }

        if reason == .oldDeviceUnavailable || reason == .newDeviceAvailable || reason == .override {
            do {
                try rebuildAndRestartEngine(recreateEngine: false)
            } catch {
                lock.lock()
                isRunning = false
                let errCb = errorHandler
                lock.unlock()
                errCb?("Ses aygıtı değişimi sonrası mikrofon yeniden başlatılamadı: \(error.localizedDescription)")
            }
        }
    }

    @objc private func handleMediaServicesReset(_ notification: Notification) {
        lock.lock()
        let shouldBeRunning = isRunning
        let errCb = errorHandler
        lock.unlock()
        guard shouldBeRunning else { return }

        do {
            try rebuildAndRestartEngine(recreateEngine: true)
        } catch {
            lock.lock()
            isRunning = false
            lock.unlock()
            errCb?("iOS medya servisi sıfırlandı ve mikrofon yeniden başlatılamadı: \(error.localizedDescription)")
        }
    }
}
