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
    private let audioEngine = AVAudioEngine()
    private let dspProcessor = ClassroomAudioProcessor()
    private let lock = NSLock()

    private var bufferHandler: ((AVAudioPCMBuffer, AVAudioFormat) -> Void)?
    private var levelHandler: ((Float) -> Void)?
    private var interruptionBeganHandler: (() -> Void)?
    private var interruptionEndedHandler: (() -> Void)?
    var errorHandler: ((String) -> Void)?
    private var isRunning = false
    private let tapLock = NSLock()
    private var _isTapInstalled = false
    private var isTapInstalled: Bool {
        get { tapLock.lock(); defer { tapLock.unlock() }; return _isTapInstalled }
        set { tapLock.lock(); defer { tapLock.unlock() }; _isTapInstalled = newValue }
    }
    private var sensitivityProfile: ClassroomSensitivityProfile = .ultraDistant
    private var hardwareNoiseSuppression = false
    private var lastLevelEmitTime: CFAbsoluteTime = 0
    private(set) var lastAudioPreprocessMs: Double = 0.0
    private(set) var lastAudioCaptureIntervalMs: Double = 0.0
    private var lastCaptureCallbackAt: CFAbsoluteTime = 0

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
        lock.unlock()

        detachSinkNodeIfNeeded()
        if audioEngine.isRunning {
            audioEngine.stop()
        }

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

    private func detachSinkNodeIfNeeded() {
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
    }

    private func installTapAndStart() throws {
        let inputNode = audioEngine.inputNode
        detachSinkNodeIfNeeded()

        lock.lock()
        let hwVP = hardwareNoiseSuppression
        lock.unlock()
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
            guard let self else { return }
            self.lock.lock()
            let handler = self.bufferHandler
            let levelCb = self.levelHandler
            let profile = self.sensitivityProfile
            self.lock.unlock()

            let dspStart = CFAbsoluteTimeGetCurrent()
            if self.lastCaptureCallbackAt > 0 {
                self.lastAudioCaptureIntervalMs = (dspStart - self.lastCaptureCallbackAt) * 1000.0
            }
            self.lastCaptureCallbackAt = dspStart
            let level = self.dspProcessor.processInPlace(buffer, sampleRate: format.sampleRate, profile: profile)
            self.lastAudioPreprocessMs = (CFAbsoluteTimeGetCurrent() - dspStart) * 1000.0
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
            lock.lock()
            isRunning = true
            lock.unlock()
        } catch {
            detachSinkNodeIfNeeded()
            throw AudioEngineError.engineStartFailed(error.localizedDescription)
        }
    }

    // MARK: - Kesinti ve Rota Değişimi Yönetimi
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
    }

    @objc private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            if audioEngine.isRunning {
                audioEngine.pause()
            }
            lock.lock()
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
                try configureAudioSession()
                if !audioEngine.isRunning {
                    try installTapAndStart()
                }
                cb?()
            } catch {
                lock.lock()
                isRunning = false
                let errCb = errorHandler
                lock.unlock()
                errCb?("Ses kesintisi sonrası mikrofon yeniden başlatılamadı: \(error.localizedDescription)")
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

        if reason == .oldDeviceUnavailable || reason == .newDeviceAvailable {
            detachSinkNodeIfNeeded()
            if audioEngine.isRunning {
                audioEngine.stop()
            }
            dspProcessor.reset()
            do {
                try configureAudioSession()
                try installTapAndStart()
            } catch {
                lock.lock()
                isRunning = false
                let errCb = errorHandler
                lock.unlock()
                errCb?("Ses aygıtı değişimi sonrası mikrofon yeniden başlatılamadı: \(error.localizedDescription)")
            }
        }
    }
}
