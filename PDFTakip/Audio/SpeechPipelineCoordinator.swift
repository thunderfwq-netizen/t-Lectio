import Foundation
import OSLog
import AVFAudio

/// 3 konuşma motorunu (Apple SpeechAnalyzer iOS 26/27, Apple SFSpeechRecognizer Watchdog, Deepgram Nova-3)
/// ve BackgroundAudioManager yaşam döngüsünü ReaderViewModel'den ayıran bağımsız ses koordinatörü.
/// Canlı STT boru hattı aşamalarının monotonic gecikme ölçüm özeti (ms).
/// HTTP tanı testi süresi (httpDiagnosticMs) canlı STT gecikmesinden ayrı tutulur.
struct PipelineLatencyTelemetry: Equatable {
    var audioCaptureIntervalMs: Double = 0.0
    var audioPreprocessMs: Double = 0.0
    var webSocketQueueMs: Double = 0.0
    var webSocketSendMs: Double = 0.0
    var transcriptParseMs: Double = 0.0
    var mainActorDeliveryMs: Double = 0.0
    var swiftUIPresentationMs: Double = 0.0
    var firstInterimTranscriptMs: Double = 0.0
    var httpDiagnosticMs: Double = 0.0
}

@MainActor
final class SpeechPipelineCoordinator {
    private static let logger = Logger(subsystem: "com.tlectio.app", category: "SpeechPipeline")
    private let audioManager = BackgroundAudioManager()
    private let appleAnalyzerSTT = SpeechAnalyzerService()
    private let appleSTT = SpeechRecognizerService()
    private let deepgramSTT = DeepgramWebSocketService()

    private(set) var isListening: Bool = false
    private var isStarting: Bool = false
    private var startGeneration: UInt64 = 0
    private var latestContextualHints: [String] = []
    private var startTask: Task<Void, Never>?
    private var fallbackTask: Task<Void, Never>?
    private var reupgradeTask: Task<Void, Never>?
    private var isInAppleFallbackForDeepgram = false
    private var fallbackCanAutoUpgrade = false
    private var pendingReupgradeSettings: AppSettings?
    private var pendingReupgradeKeyterms: [String] = []
    private var pendingReupgradeGeneration: UInt64 = 0
    private var autoReupgradeCount = 0
    private var lastAutoReupgradeAt: Date = .distantPast
    private let maxAutoReupgradesPerSession = 3
    private let reupgradeCooldownSeconds: TimeInterval = 45.0

    var onTranscript: ((String, Bool, TranscriptSource) -> Void)?
    var onStatusChange: ((String) -> Void)?
    var onAudioLevel: ((Float) -> Void)?
    var onSessionRotated: (() -> Void)?
    var onListeningStateChanged: ((Bool) -> Void)?
    var onError: ((String) -> Void)?
    private(set) var lastDiagnosticLatencyMs: Double = 0.0
    private(set) var lastMainActorDeliveryMs: Double = 0.0
    private(set) var diagnosticGeneration: UInt64 = 0
    private var activeDiagnosticAuthTask: Task<Void, Never>?
    private lazy var diagnosticSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.waitsForConnectivity = false
        cfg.timeoutIntervalForRequest = 3.5
        cfg.timeoutIntervalForResource = 4.0
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    var onAudioContinuityInterrupted: ((Int) -> Void)?
    private(set) var lastSwiftUIPresentationMs: Double = 0.0
    private(set) var lastFirstInterimTranscriptMs: Double = 0.0
    private var sessionStartMonotonic: CFAbsoluteTime = 0
    private var hasRecordedFirstInterimInSession: Bool = false

    @discardableResult
    func beginDiagnosticGeneration() -> UInt64 {
        diagnosticGeneration &+= 1
        activeDiagnosticAuthTask?.cancel()
        activeDiagnosticAuthTask = nil
        return diagnosticGeneration
    }

    func isCurrentDiagnosticGeneration(_ generation: UInt64) -> Bool {
        diagnosticGeneration == generation
    }

    func recordSwiftUIPresentationLatencyMs(_ ms: Double) {
        lastSwiftUIPresentationMs = ms
    }

    func markSessionTimingStart(at monotonicTime: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) {
        sessionStartMonotonic = monotonicTime
        lastFirstInterimTranscriptMs = 0.0
        hasRecordedFirstInterimInSession = false
    }

    func recordFirstInterimIfNeeded(isFinal: Bool, at monotonicTime: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) {
        guard !isFinal, !hasRecordedFirstInterimInSession, sessionStartMonotonic > 0 else { return }
        hasRecordedFirstInterimInSession = true
        lastFirstInterimTranscriptMs = max(0.0, (monotonicTime - sessionStartMonotonic) * 1000.0)
    }

    var latencyTelemetry: PipelineLatencyTelemetry {
        PipelineLatencyTelemetry(
            audioCaptureIntervalMs: audioManager.lastAudioCaptureIntervalMs,
            audioPreprocessMs: audioManager.lastAudioPreprocessMs,
            webSocketQueueMs: deepgramSTT.lastWebSocketQueueMs,
            webSocketSendMs: deepgramSTT.lastAudioSendLatencyMs,
            transcriptParseMs: deepgramSTT.lastTranscriptParseMs,
            mainActorDeliveryMs: lastMainActorDeliveryMs,
            swiftUIPresentationMs: lastSwiftUIPresentationMs,
            firstInterimTranscriptMs: lastFirstInterimTranscriptMs,
            httpDiagnosticMs: lastDiagnosticLatencyMs
        )
    }

    init() {
        audioManager.errorHandler = { [weak self] msg in
            Task { @MainActor in
                self?.stop(keepSessionForPiP: false)
                self?.onError?(msg)
            }
        }
    }

    func updateContextualHints(_ hints: [String]) {
        latestContextualHints = hints
        appleSTT.updateContextualStrings(hints)
        deepgramSTT.updateKeytermsMidStream(hints)
    }

    func prewarmDeepgramIfNeeded(settings: AppSettings) {
        guard settings.sttEngine == .deepgramCloud else { return }
        deepgramSTT.prewarmConnection()
    }

    func runDiagnosticTest(settings: AppSettings, onAsyncAuthUpdate: ((String) -> Void)? = nil) async -> String {
        let myDiagnosticGeneration = beginDiagnosticGeneration()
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
            return await verifyDeepgramEndpoint(apiKey: apiKey, modelName: settings.deepgramModel.displayName, expectedGeneration: myDiagnosticGeneration, onAsyncAuthUpdate: onAsyncAuthUpdate)
        }
    }

    /// F-06: Deepgram EU veri duzeyi (/v1/models) ile global kimlik dogrulama (/v1/projects) uclarini paralel test eder.
    /// Not: Deepgram'in bolgesel EU sunucusu (api.eu.deepgram.com) yonetim API'sini (/v1/projects) barindirmaz ve 404 dondurur.
    private func verifyDeepgramEndpoint(
        apiKey: String,
        modelName: String,
        expectedGeneration: UInt64,
        onAsyncAuthUpdate: ((String) -> Void)?
    ) async -> String {

        guard let euModelsURL = URL(string: "https://\(DeepgramWebSocketService.euHost)/v1/models"),
              let authURL = URL(string: "https://\(DeepgramWebSocketService.managementHost)/v1/projects") else {
            return "Yerel yapılandırma uygun; Deepgram test adresi oluşturulamadı."
        }

        let diagStart = CFAbsoluteTimeGetCurrent()
        let euSession = diagnosticSession

        func fetchStatus(url: URL, session: URLSession, timeout: TimeInterval) async -> Result<Int, Error> {
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.timeoutInterval = timeout
            req.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
            do {
                let (_, response) = try await session.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                return .success(code)
            } catch {
                return .failure(error)
            }
        }

        // 1) Yalnızca EU veri düzeyi kritik yoldadır — yanıt gelir gelmez 0 ms ek beklemeyle gösterilir.
        let euStatus = await fetchStatus(url: euModelsURL, session: euSession, timeout: 3.5)
        lastDiagnosticLatencyMs = (CFAbsoluteTimeGetCurrent() - diagStart) * 1000.0

        let euCode: Int
        switch euStatus {
        case .success(let code):
            euCode = code
        case .failure(let error):
            Self.logger.error("Deepgram EU erisim testi basarisiz: \(error.localizedDescription, privacy: .public)")
            if let globalModelsURL = URL(string: "https://\(DeepgramWebSocketService.managementHost)/v1/models"),
               case .success(let globalCode) = await fetchStatus(url: globalModelsURL, session: euSession, timeout: 3.0),
               (200...299).contains(globalCode) {
                return "Deepgram EU yavaş/zaman aşımı; Global sunucu erişilebilir — canlı oturumda otomatik yedek kullanılacak."
            }
            return "Yerel yapılandırma uygun; ancak Deepgram EU sunucusuna ulaşılamadı (\(error.localizedDescription))."
        }

        if euCode == 401 {
            return "Deepgram API anahtarı geçersiz veya reddedildi (HTTP 401)."
        }
        if euCode == 402 {
            return "Deepgram hesap bakiyesi yetersiz (HTTP 402); canlı oturumda Apple Speech yedeği kullanılır."
        }
        if euCode == 403 {
            return "Deepgram API anahtarı EU sunucusu tarafından reddedildi (HTTP 403)."
        }
        guard (200...299).contains(euCode) else {
            Self.logger.error("Deepgram EU beklenmeyen HTTP kodu: \(euCode)")
            return "Deepgram EU sunucusu beklenmeyen yanıt döndürdü (HTTP \(euCode))."
        }

        // 2) Global /v1/projects kimlik doğrulaması kritik yolu hiç bekletmeden arka planda bağımsız tamamlanır.
        if let onAsyncAuthUpdate {
            let session = self.diagnosticSession
            activeDiagnosticAuthTask = Task { @MainActor [weak self] in
                let authStatus = await fetchStatus(url: authURL, session: session, timeout: 2.5)
                guard !Task.isCancelled, let self, self.isCurrentDiagnosticGeneration(expectedGeneration) else { return }
                if case .success(let authCode) = authStatus {
                    switch authCode {
                    case 401:
                        onAsyncAuthUpdate("Deepgram API anahtarı geçersiz veya reddedildi (HTTP 401).")
                    case 402:
                        onAsyncAuthUpdate("Deepgram hesap bakiyesi yetersiz (HTTP 402); canlı oturumda Apple Speech yedeği kullanılır.")
                    case 200...299:
                        onAsyncAuthUpdate("Hazır: Mikrofon, API anahtarı ve Deepgram EU (\(modelName)) sunucu bağlantısı doğrulandı.")
                    default:
                        break
                    }
                }
            }
        }

        return "Hazır: Mikrofon ve Deepgram EU (\(modelName)) sunucu bağlantısı doğrulandı."
    }

    func start(
        settings: AppSettings,
        documentKeyterms: [String],
        initialContextualHints: [String]
    ) {
        guard !isStarting, !isListening else { return }
        startGeneration &+= 1
        let myGeneration = startGeneration
        markSessionTimingStart()
        latestContextualHints = initialContextualHints

        // Mikrofon izni zaten verilmisse Deepgram WebSocket + AVAudioEngine sifir await gecikmesiyle paralel baslar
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
            }
        }
    }

    func stop(keepSessionForPiP: Bool) {
        startGeneration &+= 1
        startTask?.cancel()
        startTask = nil
        fallbackTask?.cancel()
        fallbackTask = nil
        reupgradeTask?.cancel()
        reupgradeTask = nil
        isInAppleFallbackForDeepgram = false
        fallbackCanAutoUpgrade = false
        pendingReupgradeSettings = nil
        autoReupgradeCount = 0
        isStarting = false
        audioManager.stopEngine(deactivateSession: !keepSessionForPiP)
        appleAnalyzerSTT.stop()
        appleSTT.stop()
        deepgramSTT.stop()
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
                    guard let self, self.startGeneration == expectedGeneration else { return }
                    self.recordFirstInterimIfNeeded(isFinal: isFinal)
                    self.onTranscript?(transcript, isFinal, .appleAnalyzer)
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
                                    guard let self, self.startGeneration == expectedGeneration else { return }
                                    self.onTranscript?(transcript, isFinal, .appleAnalyzer)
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
        let expectedGen = startGeneration
        appleSTT.updateContextualStrings(hints)
        appleSTT.start(
            language: settings.speechLanguage,
            preferOnDevice: settings.preferOnDeviceRecognition,
            onTranscript: { [weak self] transcript, isFinal in
                Task { @MainActor [weak self] in
                    guard let self, self.startGeneration == expectedGen else { return }
                    self.recordFirstInterimIfNeeded(isFinal: isFinal)
                    self.onTranscript?(transcript, isFinal, .appleSpeech)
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
        deepgramSTT.onAudioQueueOverflow = { [weak self] droppedCount in
            Task { @MainActor [weak self] in
                guard let self, self.startGeneration == expectedGeneration else { return }
                self.onAudioContinuityInterrupted?(droppedCount)
            }
        }
        deepgramSTT.start(
            apiKey: apiKey,
            language: settings.speechLanguage,
            model: settings.deepgramModel,
            keyterms: keyterms,
            onTranscript: { [weak self] transcript, isFinal in
                let emittedAt = CFAbsoluteTimeGetCurrent()
                Task { @MainActor [weak self] in
                    guard let self, self.startGeneration == expectedGeneration else { return }
                    self.lastMainActorDeliveryMs = (CFAbsoluteTimeGetCurrent() - emittedAt) * 1000.0
                    self.recordFirstInterimIfNeeded(isFinal: isFinal)
                    self.onTranscript?(transcript, isFinal, .deepgram)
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
                    guard let self else { return }
                    let liveHints = self.latestContextualHints.isEmpty ? fallbackHints : self.latestContextualHints
                    self.fallbackFromDeepgramToAppleSTT(
                        reason: reason,
                        settings: settings,
                        hints: liveHints,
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

    private func fallbackFromDeepgramToAppleSTT(
        reason: String,
        settings: AppSettings,
        hints: [String],
        expectedGeneration: UInt64
    ) {
        guard isListening, startGeneration == expectedGeneration, fallbackTask == nil else { return }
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
            self.isInAppleFallbackForDeepgram = true
            self.fallbackCanAutoUpgrade = !reason.contains("402")
            self.pendingReupgradeSettings = settings
            self.pendingReupgradeKeyterms = hints
            self.pendingReupgradeGeneration = expectedGeneration
            self.deepgramSTT.onNetworkRestored = { [weak self] in
                Task { @MainActor [weak self] in
                    self?.upgradeBackToDeepgramIfEligible()
                }
            }
            self.onSessionRotated?()
            self.onStatusChange?("Deepgram bağlantısı koptu — Apple Speech ile devam ediliyor")
        }
    }

    /// O1: Geçici ağ kesintisi sonrası internet geri geldiğinde Apple Speech yedeğinden otomatik olarak Deepgram EU'ya geri yükseltir.
    private func upgradeBackToDeepgramIfEligible() {
        let now = Date()
        guard isListening,
              isInAppleFallbackForDeepgram,
              fallbackCanAutoUpgrade,
              reupgradeTask == nil,
              autoReupgradeCount < maxAutoReupgradesPerSession,
              now.timeIntervalSince(lastAutoReupgradeAt) >= reupgradeCooldownSeconds,
              let savedSettings = pendingReupgradeSettings,
              let apiKey = KeychainHelper.loadDeepgramAPIKey(), !apiKey.isEmpty else {
            return
        }
        autoReupgradeCount += 1
        lastAutoReupgradeAt = now
        let expectedGen = pendingReupgradeGeneration
        let hints = latestContextualHints.isEmpty ? pendingReupgradeKeyterms : latestContextualHints

        reupgradeTask = Task { [weak self] in
            defer { self?.reupgradeTask = nil }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled,
                  let self,
                  self.isListening,
                  self.isInAppleFallbackForDeepgram,
                  self.startGeneration == expectedGen else { return }

            self.isInAppleFallbackForDeepgram = false
            self.fallbackCanAutoUpgrade = false
            self.appleSTT.stop()
            self.audioManager.stopEngine(deactivateSession: false)
            self.onStatusChange?("İnternet geri geldi — Deepgram EU'ya geçiliyor...")
            self.startWithDeepgram(
                apiKey: apiKey,
                settings: savedSettings,
                keyterms: hints,
                fallbackHints: hints,
                expectedGeneration: expectedGen
            )
            self.onSessionRotated?()
        }
    }
}
