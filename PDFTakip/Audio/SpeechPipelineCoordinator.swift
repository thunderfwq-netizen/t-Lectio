import Foundation
import AVFAudio
import Network

/// Konuşma motorlarını (Apple SpeechAnalyzer, Apple SFSpeechRecognizer, Deepgram Nova-3 ve
/// diğer bulut STT sağlayıcıları) ve BackgroundAudioManager yaşam döngüsünü ReaderViewModel'den ayıran bağımsız ses koordinatörü.
@MainActor
final class SpeechPipelineCoordinator {
    private let audioManager = BackgroundAudioManager()
    private let appleAnalyzerSTT = SpeechAnalyzerService()
    private let appleSTT = SpeechRecognizerService()
    private let deepgramSTT = DeepgramWebSocketService()
    private let cloudSTT = CloudSTTStreamingService()

    private(set) var isListening: Bool = false
    private var isStarting: Bool = false
    private var startGeneration: UInt64 = 0
    private struct PendingCloudRecovery {
        let engine: STTEngineMode
        let apiKey: String
        let settings: AppSettings
        let keyterms: [String]
        let hints: [String]
        let generation: UInt64
        let enteredAt: Date
    }

    private var startTask: Task<Void, Never>?
    private var fallbackTask: Task<Void, Never>?
    private var pendingCloudRecovery: PendingCloudRecovery?
    private var recoveryMonitor: NWPathMonitor?
    private var recoveryTask: Task<Void, Never>?
    private var lastRecoveryAttemptAt: Date = .distantPast

    var onTranscript: ((String, Bool) -> Void)?
    var onStatusChange: ((String) -> Void)?
    var onAudioLevel: ((Float) -> Void)?
    var onSessionRotated: (() -> Void)?
    var onListeningStateChanged: ((Bool) -> Void)?
    var onError: ((String) -> Void)?

    init() {
        audioManager.errorHandler = { [weak self] msg in
            Task { @MainActor in
                self?.stop(keepSessionForPiP: false)
                self?.onError?(msg)
            }
        }
    }

    func updateContextualHints(_ words: [String]) {
        appleSTT.updateContextualStrings(words)
    }

    func prewarmDeepgramIfNeeded(settings: AppSettings) {
        guard settings.sttEngine == .deepgramCloud else { return }
        deepgramSTT.prewarmConnection()
    }

    /// Kullanıcı çevrimdışı yedekteyken Ayarlar'dan motoru değiştirdiyse bekleyen bulut dönüşünü iptal eder veya güncel ayarları senkronlar.
    func syncActiveSettings(_ newSettings: AppSettings) {
        guard let pending = pendingCloudRecovery else { return }
        if newSettings.sttEngine != pending.engine {
            cancelCloudRecoveryMonitor()
        } else {
            pendingCloudRecovery = PendingCloudRecovery(
                engine: pending.engine,
                apiKey: pending.apiKey,
                settings: newSettings,
                keyterms: pending.keyterms,
                hints: pending.hints,
                generation: pending.generation,
                enteredAt: pending.enteredAt
            )
        }
    }

    func runDiagnosticTest(settings: AppSettings) async -> String {
        let micGranted = await audioManager.requestMicrophonePermission()
        guard micGranted else {
            return "Mikrofon izni verilmedi. Ayarlar > t'Lectio üzerinden izin verin."
        }
        switch settings.sttEngine {
        case .appleAnalyzer, .appleSpeech:
            let speechGranted = await appleSTT.requestAuthorization()
            guard speechGranted else {
                return "Konuşma tanıma izni verilmedi."
            }
            return "Hazır: Mikrofon ve \(settings.sttEngine.rawValue) (\(settings.speechLanguage.displayName)) doğrulandı."
        case .deepgramCloud:
            guard let apiKey = KeychainHelper.loadDeepgramAPIKey(), !apiKey.isEmpty else {
                return "Deepgram API anahtarı eksik. Keychain'e anahtar ekleyin."
            }
            guard DeepgramWebSocketService.buildListenURL(
                model: settings.deepgramModel,
                language: settings.speechLanguage,
                keyterms: []
            ) != nil else {
                return "Deepgram bağlantı adresi oluşturulamadı."
            }
            return "Hazır: Mikrofon, Keychain anahtarı ve Deepgram \(settings.deepgramModel.displayName) doğrulandı."
        case .speechmatics, .assemblyAI, .googleCloudSTT, .gladia, .azureSpeech, .elevenLabsScribe:
            guard let apiKey = KeychainHelper.loadAPIKey(for: settings.sttEngine), !apiKey.isEmpty else {
                return "\(settings.sttEngine.shortDisplayName) API anahtarı eksik. Bağlantılar bölümünden anahtar ekleyin."
            }
            if settings.sttEngine.requiresRegion {
                let region = KeychainHelper.loadAzureRegion()
                return "Hazır: Mikrofon, \(settings.sttEngine.shortDisplayName) anahtarı ve bölge (\(region)) doğrulandı."
            }
            return "Hazır: Mikrofon, Keychain anahtarı ve \(settings.sttEngine.rawValue) (\(settings.speechLanguage.displayName)) doğrulandı."
        }
    }

    func start(
        settings: AppSettings,
        documentKeyterms: [String],
        initialContextualHints: [String]
    ) {
        guard !isStarting, !isListening else { return }
        startGeneration &+= 1
        let myGeneration = startGeneration

        // Mikrofon izni zaten verilmisse bulut motorlari sifir await gecikmesiyle baslar
        if settings.sttEngine == .deepgramCloud && audioManager.hasMicrophonePermission {
            startTask?.cancel()
            startTask = nil
            guard let apiKey = KeychainHelper.loadDeepgramAPIKey(), !apiKey.isEmpty else {
                onError?("Deepgram Nova-3 motoru için Ayarlar ekranından geçerli bir Deepgram API anahtarı girin.")
                return
            }
            startWithDeepgram(
                apiKey: apiKey,
                settings: settings,
                keyterms: documentKeyterms,
                fallbackHints: initialContextualHints,
                expectedGeneration: myGeneration
            )
            return
        }

        if settings.sttEngine.isCloudProvider && settings.sttEngine != .deepgramCloud && audioManager.hasMicrophonePermission {
            startTask?.cancel()
            startTask = nil
            guard let apiKey = KeychainHelper.loadAPIKey(for: settings.sttEngine), !apiKey.isEmpty else {
                onError?("\(settings.sttEngine.shortDisplayName) motoru için Ayarlar > Bağlantılar ekranından API anahtarı ekleyin.")
                return
            }
            startWithCloudSTT(
                engine: settings.sttEngine,
                apiKey: apiKey,
                settings: settings,
                fallbackHints: initialContextualHints,
                expectedGeneration: myGeneration
            )
            return
        }

        isStarting = true
        startTask?.cancel()
        startTask = Task {
            defer { isStarting = false }

            let micGranted = await audioManager.requestMicrophonePermission()
            guard !Task.isCancelled, startGeneration == myGeneration else { return }
            guard micGranted else {
                onError?(AudioEngineError.microphonePermissionDenied.localizedDescription)
                return
            }

            switch settings.sttEngine {
            case .appleAnalyzer:
                let speechGranted = await appleSTT.requestAuthorization()
                guard !Task.isCancelled, startGeneration == myGeneration else { return }
                guard speechGranted else {
                    onError?("Konuşma tanıma izni verilmedi. Lütfen Ayarlar > t'Lectio üzerinden izin verin.")
                    return
                }
                let startedModern = await startWithSpeechAnalyzer(settings: settings, expectedGeneration: myGeneration)
                guard !Task.isCancelled, startGeneration == myGeneration else { return }
                if !startedModern {
                    startWithClassicAppleSTT(settings: settings, hints: initialContextualHints)
                }

            case .appleSpeech:
                let speechGranted = await appleSTT.requestAuthorization()
                guard !Task.isCancelled, startGeneration == myGeneration else { return }
                guard speechGranted else {
                    onError?("Konuşma tanıma izni verilmedi. Lütfen Ayarlar > t'Lectio üzerinden izin verin.")
                    return
                }
                startWithClassicAppleSTT(settings: settings, hints: initialContextualHints)

            case .deepgramCloud:
                guard !Task.isCancelled, startGeneration == myGeneration else { return }
                guard let apiKey = KeychainHelper.loadDeepgramAPIKey(), !apiKey.isEmpty else {
                    onError?("Deepgram Nova-3 motoru için Ayarlar ekranından geçerli bir Deepgram API anahtarı girin.")
                    return
                }
                startWithDeepgram(
                    apiKey: apiKey,
                    settings: settings,
                    keyterms: documentKeyterms,
                    fallbackHints: initialContextualHints,
                    expectedGeneration: myGeneration
                )

            case .speechmatics, .assemblyAI, .googleCloudSTT, .gladia, .azureSpeech, .elevenLabsScribe:
                guard !Task.isCancelled, startGeneration == myGeneration else { return }
                guard let apiKey = KeychainHelper.loadAPIKey(for: settings.sttEngine), !apiKey.isEmpty else {
                    onError?("\(settings.sttEngine.shortDisplayName) motoru için Ayarlar > Bağlantılar ekranından API anahtarı ekleyin.")
                    return
                }
                startWithCloudSTT(
                    engine: settings.sttEngine,
                    apiKey: apiKey,
                    settings: settings,
                    fallbackHints: initialContextualHints,
                    expectedGeneration: myGeneration
                )
            }
        }
    }

    func stop(keepSessionForPiP: Bool) {
        startGeneration &+= 1
        startTask?.cancel()
        startTask = nil
        fallbackTask?.cancel()
        fallbackTask = nil
        cancelCloudRecoveryMonitor()
        isStarting = false
        audioManager.stopEngine(deactivateSession: !keepSessionForPiP)
        appleAnalyzerSTT.stop()
        appleSTT.stop()
        deepgramSTT.stop()
        cloudSTT.stop()
        isListening = false
        onListeningStateChanged?(false)
        onAudioLevel?(0.0)
        onStatusChange?("Dinleme duraklatıldı")
    }

    private func startWithSpeechAnalyzer(settings: AppSettings, expectedGeneration: UInt64) async -> Bool {
        let started = await appleAnalyzerSTT.startIfSupported(
            language: settings.speechLanguage,
            onTranscript: { [weak self] transcript, isFinal in
                Task { @MainActor [weak self] in
                    self?.onTranscript?(transcript, isFinal)
                }
            },
            onStatusChange: { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.onStatusChange?(status)
                }
            },
            onError: { [weak self] msg in
                Task { @MainActor [weak self] in
                    self?.stop(keepSessionForPiP: false)
                    self?.onError?(msg)
                }
            }
        )

        guard started, !Task.isCancelled, startGeneration == expectedGeneration else {
            appleAnalyzerSTT.stop()
            return false
        }

        do {
            try audioManager.startEngine(
                sensitivityProfile: settings.classroomModeEnabled ? settings.classroomSensitivity : .closeRange,
                hardwareNoiseSuppression: settings.enableHardwareNoiseSuppression,
                onBuffer: { [weak self] buffer, format in
                    self?.appleAnalyzerSTT.appendAudioBuffer(buffer, inputFormat: format)
                },
                onAudioLevel: { [weak self] level in
                    DispatchQueue.main.async { self?.onAudioLevel?(level) }
                },
                onInterruptionBegan: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Ses kesintisi — bekleniyor...")
                    }
                },
                onInterruptionEnded: { [weak self] in
                    Task { @MainActor [weak self] in
                        guard let self, self.isListening else { return }
                        self.onStatusChange?("Kesinti bitti — SpeechAnalyzer yeniden bağlanıyor...")
                        let restarted = await self.appleAnalyzerSTT.startIfSupported(
                            language: settings.speechLanguage,
                            onTranscript: { [weak self] transcript, isFinal in
                                Task { @MainActor [weak self] in
                                    self?.onTranscript?(transcript, isFinal)
                                }
                            },
                            onStatusChange: { [weak self] status in
                                Task { @MainActor [weak self] in
                                    self?.onStatusChange?(status)
                                }
                            },
                            onError: { [weak self] msg in
                                Task { @MainActor [weak self] in
                                    self?.stop(keepSessionForPiP: false)
                                    self?.onError?(msg)
                                }
                            }
                        )
                        guard self.isListening else {
                            self.appleAnalyzerSTT.stop()
                            return
                        }
                        if !restarted {
                            self.stop(keepSessionForPiP: false)
                            self.onStatusChange?("SpeechAnalyzer yeniden başlatılamadı — dinleme durduruldu")
                            self.onError?("Ses kesintisi sonrası SpeechAnalyzer yeniden başlatılamadı.")
                        }
                    }
                }
            )
            isListening = true
            onListeningStateChanged?(true)
            return true
        } catch {
            appleAnalyzerSTT.stop()
            onError?(error.localizedDescription)
            return false
        }
    }

    private func startWithClassicAppleSTT(settings: AppSettings, hints: [String]) {
        appleSTT.updateContextualStrings(hints)
        appleSTT.start(
            language: settings.speechLanguage,
            preferOnDevice: settings.preferOnDeviceRecognition,
            onTranscript: { [weak self] transcript, isFinal in
                Task { @MainActor [weak self] in
                    self?.onTranscript?(transcript, isFinal)
                }
            },
            onSessionRotated: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.onSessionRotated?()
                }
            },
            onStatusChange: { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.onStatusChange?(status)
                }
            },
            onError: { [weak self] msg in
                Task { @MainActor [weak self] in
                    self?.stop(keepSessionForPiP: false)
                    self?.onError?(msg)
                }
            }
        )

        do {
            try audioManager.startEngine(
                sensitivityProfile: settings.classroomModeEnabled ? settings.classroomSensitivity : .closeRange,
                hardwareNoiseSuppression: settings.enableHardwareNoiseSuppression,
                onBuffer: { [weak self] buffer, _ in
                    self?.appleSTT.appendAudioBuffer(buffer)
                },
                onAudioLevel: { [weak self] level in
                    DispatchQueue.main.async { self?.onAudioLevel?(level) }
                },
                onInterruptionBegan: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Ses kesintisi (arama vb.) — bekleniyor...")
                    }
                },
                onInterruptionEnded: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.appleSTT.forceRotateNow()
                        self?.onStatusChange?("Kesinti bitti — dinleme otomatik devam ediyor")
                    }
                }
            )
            isListening = true
            onListeningStateChanged?(true)
        } catch {
            appleSTT.stop()
            isListening = false
            onListeningStateChanged?(false)
            onAudioLevel?(0.0)
            onError?(error.localizedDescription)
        }
    }

    private func startWithDeepgram(
        apiKey: String,
        settings: AppSettings,
        keyterms: [String],
        fallbackHints: [String],
        expectedGeneration: UInt64
    ) {
        deepgramSTT.start(
            apiKey: apiKey,
            language: settings.speechLanguage,
            model: settings.deepgramModel,
            keyterms: keyterms,
            onTranscript: { [weak self] transcript, isFinal in
                Task { @MainActor [weak self] in
                    self?.onTranscript?(transcript, isFinal)
                }
            },
            onStatusChange: { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.onStatusChange?(status)
                }
            },
            onError: { [weak self] message in
                Task { @MainActor [weak self] in
                    self?.stop(keepSessionForPiP: false)
                    self?.onError?(message)
                }
            },
            onReconnected: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.onSessionRotated?()
                }
            },
            onConnectionLost: { [weak self] reason in
                Task { @MainActor [weak self] in
                    self?.fallbackFromDeepgramToAppleSTT(
                        reason: reason,
                        apiKey: apiKey,
                        keyterms: keyterms,
                        settings: settings,
                        hints: fallbackHints,
                        expectedGeneration: expectedGeneration
                    )
                }
            }
        )

        do {
            try audioManager.startEngine(
                sensitivityProfile: settings.classroomModeEnabled ? settings.classroomSensitivity : .closeRange,
                hardwareNoiseSuppression: settings.enableHardwareNoiseSuppression,
                onBuffer: { [weak self] buffer, format in
                    self?.deepgramSTT.sendAudioBuffer(buffer, inputFormat: format)
                },
                onAudioLevel: { [weak self] level in
                    DispatchQueue.main.async { self?.onAudioLevel?(level) }
                },
                onInterruptionBegan: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Ses kesintisi — bekleniyor...")
                    }
                },
                onInterruptionEnded: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Kesinti bitti — Deepgram akışı devam ediyor")
                    }
                }
            )
            isListening = true
            onListeningStateChanged?(true)
        } catch {
            deepgramSTT.stop()
            onError?(error.localizedDescription)
        }
    }

    private func startWithCloudSTT(
        engine: STTEngineMode,
        apiKey: String,
        settings: AppSettings,
        fallbackHints: [String],
        expectedGeneration: UInt64
    ) {
        let region = KeychainHelper.loadAzureRegion()
        cloudSTT.start(
            engine: engine,
            apiKey: apiKey,
            region: region,
            language: settings.speechLanguage,
            onTranscript: { [weak self] transcript, isFinal in
                Task { @MainActor [weak self] in
                    self?.onTranscript?(transcript, isFinal)
                }
            },
            onStatusChange: { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.onStatusChange?(status)
                }
            },
            onError: { [weak self] message in
                Task { @MainActor [weak self] in
                    self?.stop(keepSessionForPiP: false)
                    self?.onError?(message)
                }
            },
            onConnectionLost: { [weak self] reason in
                Task { @MainActor [weak self] in
                    self?.fallbackFromCloudSTTToAppleSTT(
                        engine: engine,
                        apiKey: apiKey,
                        reason: reason,
                        settings: settings,
                        hints: fallbackHints,
                        expectedGeneration: expectedGeneration
                    )
                }
            }
        )

        do {
            try audioManager.startEngine(
                sensitivityProfile: settings.classroomModeEnabled ? settings.classroomSensitivity : .closeRange,
                hardwareNoiseSuppression: settings.enableHardwareNoiseSuppression,
                onBuffer: { [weak self] buffer, format in
                    self?.cloudSTT.sendAudioBuffer(buffer, inputFormat: format)
                },
                onAudioLevel: { [weak self] level in
                    DispatchQueue.main.async { self?.onAudioLevel?(level) }
                },
                onInterruptionBegan: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Ses kesintisi — bekleniyor...")
                    }
                },
                onInterruptionEnded: { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.onStatusChange?("Kesinti bitti — \(engine.shortDisplayName) akışı devam ediyor")
                    }
                }
            )
            isListening = true
            onListeningStateChanged?(true)
        } catch {
            cloudSTT.stop()
            onError?(error.localizedDescription)
        }
    }

    private func shouldAutoRecoverCloud(for reason: String) -> Bool {
        let lower = reason.lowercased()
        // Kimlik doğrulama veya bakiye hatalarında ağ dönünce sonsuz yeniden deneme yapma
        let nonRecoverableHints = ["401", "403", "anahtar", "yetkisiz", "bakiye", "kota", "quota", "unauthorized"]
        return !nonRecoverableHints.contains { lower.contains($0) }
    }

    private func fallbackFromDeepgramToAppleSTT(
        reason: String,
        apiKey: String,
        keyterms: [String],
        settings: AppSettings,
        hints: [String],
        expectedGeneration: UInt64
    ) {
        guard isListening, startGeneration == expectedGeneration, fallbackTask == nil else { return }
        cancelCloudRecoveryMonitor()
        onStatusChange?("Deepgram bağlantısı koptu — Apple Speech'e geçiliyor...")
        deepgramSTT.stop()
        audioManager.stopEngine(deactivateSession: false)

        fallbackTask = Task { [weak self] in
            defer { self?.fallbackTask = nil }
            guard let self else { return }

            let speechGranted = await self.appleSTT.requestAuthorization()
            guard !Task.isCancelled, self.startGeneration == expectedGeneration, self.isListening else { return }
            guard speechGranted else {
                self.stop(keepSessionForPiP: false)
                self.onError?("\(reason) Apple Speech izni verilmediği için yedek motora geçilemedi.")
                return
            }

            self.startWithClassicAppleSTT(settings: settings, hints: hints)
            guard self.isListening else { return }
            self.onSessionRotated?()
            self.onStatusChange?("Çevrimdışı (Apple Speech) — internet gelince Deepgram'a dönülecek")

            if self.shouldAutoRecoverCloud(for: reason) {
                self.armCloudRecoveryMonitor(
                    PendingCloudRecovery(
                        engine: .deepgramCloud,
                        apiKey: apiKey,
                        settings: settings,
                        keyterms: keyterms,
                        hints: hints,
                        generation: expectedGeneration,
                        enteredAt: Date()
                    )
                )
            }
        }
    }

    private func fallbackFromCloudSTTToAppleSTT(
        engine: STTEngineMode,
        apiKey: String,
        reason: String,
        settings: AppSettings,
        hints: [String],
        expectedGeneration: UInt64
    ) {
        guard isListening, startGeneration == expectedGeneration, fallbackTask == nil else { return }
        cancelCloudRecoveryMonitor()
        onStatusChange?("\(engine.shortDisplayName) bağlantısı koptu — Apple Speech'e geçiliyor...")
        cloudSTT.stop()
        audioManager.stopEngine(deactivateSession: false)

        fallbackTask = Task { [weak self] in
            defer { self?.fallbackTask = nil }
            guard let self else { return }

            let speechGranted = await self.appleSTT.requestAuthorization()
            guard !Task.isCancelled, self.startGeneration == expectedGeneration, self.isListening else { return }
            guard speechGranted else {
                self.stop(keepSessionForPiP: false)
                self.onError?("\(reason) Apple Speech izni verilmediği için yedek motora geçilemedi.")
                return
            }

            self.startWithClassicAppleSTT(settings: settings, hints: hints)
            guard self.isListening else { return }
            self.onSessionRotated?()
            self.onStatusChange?("Çevrimdışı (Apple Speech) — internet gelince \(engine.shortDisplayName) motoruna dönülecek")

            if self.shouldAutoRecoverCloud(for: reason) {
                self.armCloudRecoveryMonitor(
                    PendingCloudRecovery(
                        engine: engine,
                        apiKey: apiKey,
                        settings: settings,
                        keyterms: [],
                        hints: hints,
                        generation: expectedGeneration,
                        enteredAt: Date()
                    )
                )
            }
        }
    }

    // MARK: - Ağ Geri Gelince Otomatik Bulut Motoruna Dönüş (Auto-Failback)
    private func armCloudRecoveryMonitor(_ recovery: PendingCloudRecovery) {
        cancelCloudRecoveryMonitor()
        pendingCloudRecovery = recovery

        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "com.tlectio.speech.cloudrecovery", qos: .utility)
        var sawUnsatisfied = false

        monitor.pathUpdateHandler = { [weak self] path in
            let isSatisfied = (path.status == .satisfied)
            if !isSatisfied {
                sawUnsatisfied = true
                return
            }
            let transitionedFromOffline = sawUnsatisfied
            Task { @MainActor [weak self] in
                guard let self,
                      let pending = self.pendingCloudRecovery,
                      self.isListening,
                      self.startGeneration == pending.generation else { return }

                // Uçak modu kapandığında veya kısa kopma sonrası DNS/Wi-Fi oturması için debounce
                let elapsedSinceFallback = Date().timeIntervalSince(pending.enteredAt)
                guard transitionedFromOffline || elapsedSinceFallback >= 6.0 else { return }

                let cooldownRemaining = max(0, 8.0 - Date().timeIntervalSince(self.lastRecoveryAttemptAt))
                let waitSeconds = max(1.8, cooldownRemaining)

                self.recoveryTask?.cancel()
                self.recoveryTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(waitSeconds * 1_000_000_000))
                    guard !Task.isCancelled,
                          let self,
                          let activePending = self.pendingCloudRecovery,
                          self.isListening,
                          self.startGeneration == activePending.generation else { return }
                    self.performCloudRecovery(activePending)
                }
            }
        }
        monitor.start(queue: queue)
        recoveryMonitor = monitor
    }

    private func performCloudRecovery(_ recovery: PendingCloudRecovery) {
        cancelCloudRecoveryMonitor()
        lastRecoveryAttemptAt = Date()

        onStatusChange?("İnternet geri geldi — \(recovery.engine.shortDisplayName) yeniden bağlanıyor...")
        appleSTT.stop()
        audioManager.stopEngine(deactivateSession: false)
        onSessionRotated?()

        if recovery.engine == .deepgramCloud {
            startWithDeepgram(
                apiKey: recovery.apiKey,
                settings: recovery.settings,
                keyterms: recovery.keyterms,
                fallbackHints: recovery.hints,
                expectedGeneration: recovery.generation
            )
        } else {
            startWithCloudSTT(
                engine: recovery.engine,
                apiKey: recovery.apiKey,
                settings: recovery.settings,
                fallbackHints: recovery.hints,
                expectedGeneration: recovery.generation
            )
        }
    }

    private func cancelCloudRecoveryMonitor() {
        recoveryTask?.cancel()
        recoveryTask = nil
        recoveryMonitor?.cancel()
        recoveryMonitor = nil
        pendingCloudRecovery = nil
    }
}
