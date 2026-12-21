import Foundation
import Observation
import SwiftUI
import UIKit
import QuartzCore
@preconcurrency import PDFKit
import AudioToolbox
import UserNotifications

/// Modüler okuma koordinatörü: Ses boru hattını `SpeechPipelineCoordinator`'a,
/// kelime defteri + AI anlam işlemlerini `VocabularyStore`'a devreder.
/// Arka plan PDF içe aktarma iptal ve nesil (generation) kilidi — MainActor dışından güvenle okunur.
final class ImportCancelGate: @unchecked Sendable {
    let lock = NSLock()
    var generation: UInt64 = 0
    var isCancelled: Bool = false

    func beginNewImport() -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        generation &+= 1
        isCancelled = false
        return generation
    }

    func currentGeneration() -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        return generation
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        generation &+= 1
        isCancelled = true
    }

    func isActive(_ gen: UInt64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generation == gen && !isCancelled
    }
}

@MainActor
@Observable
final class ReaderViewModel {
    // MARK: - Yayınlanan Durumlar
    var extractedDoc: ExtractedPDFDocument?
    var pdfDocument: PDFDocument?
    var currentWordIndex: Int = 0
    var uiSyncedWordIndex: Int = 0
    var viewMode: ReaderViewMode = .pdf

    var isListening: Bool = false
    var isSimulating: Bool = false
    var isPiPActive: Bool = false
    var isImportingPDF: Bool = false
    var audioInputLevel: Float = 0.0
    var statusBanner: String = "PDF seçin ve okumaya başlayın"
    var alertMessage: String?
    var showAlert: Bool = false

    var settings: AppSettings
    var stats = SessionStats()
    var vocabularyItems: [VocabularyItem] = []
    var readingHistory: [ReadingSessionRecord] = []
    var libraryItems: [LibraryDocumentItem] = []
    var showLibrarySheet: Bool = false
    var learningRefreshToken: Int = 0

    var selectedTokenForVocab: WordToken?
    var hasDeepgramKey: Bool = false
    var hasGeminiKey: Bool = false
    var hasGroqKey: Bool = false
    var hasCloudflareKey: Bool = false
    var lastTurnAIDiagnostic: String = "Hazır"
    var savedCloudEngineKeys: Set<STTEngineMode> = []
    var cloudUsageTick: Int = 0
    var azureRegion: String = KeychainHelper.loadAzureRegion()
    var liveQuotaInfo: LiveProviderQuotaInfo?
    var liveQuotaError: String?
    var isFetchingLiveQuota: Bool = false
    var pendingFailedOCRPages: [Int] = []
    var showManualOCRPageSheet: Bool = false
    var sttTestResult: String?
    var isTestingSTT: Bool = false
    var spotlightFlashToken: Int = 0
    var isNameAlertActive: Bool = false
    var matchedTriggerWord: String?
    var isOffTextSpeechDetected: Bool = false
    var isAmphitheaterModeEnabled: Bool = false
    var lastPipelineLatencyMs: Double = 0.0
    var averagePipelineLatencyMs: Double = 0.0

    var hasAnyTurnAIKey: Bool {
        hasGroqKey || hasCloudflareKey || hasGeminiKey
    }

    private static let amphitheaterModeEnabledKey = "tlectio.amphitheaterMode.enabled"
    private static let amphitheaterSnapshotKey = "tlectio.amphitheaterMode.previousSettings"

    static let amphitheaterToleranceTuning = SpeechToleranceTuning(
        letterConfusionEnabled: true,
        mispronunciationEnabled: true,
        wordSkipResilienceEnabled: true,
        maxSkippedWords: 4,
        strictnessLevel: 0.70,
        offTextDelaySeconds: 6.0
    )

    // MARK: - Modüler Alt Servisler
    let pipManager = PiPMiniCardManager()
    nonisolated let extractor = PDFExtractor()
    let matcher = WordMatcherEngine()
    let persistence = PersistenceStore()
    let learningStore = LearningIntelligenceStore()
    let cloudUsageStore = CloudSTTUsageStore()
    let speechPipeline = SpeechPipelineCoordinator()
    let simulatorService = ReadingSimulatorService()
    let vocabularyStore: VocabularyStore

    @ObservationIgnored var sessionTimer: Timer?
    @ObservationIgnored var isAppInForeground: Bool = true
    @ObservationIgnored var lastProgressSaveDate: Date = .distantPast
    @ObservationIgnored var lastWordAdvanceDate: Date? = nil
    @ObservationIgnored var lastRecordedHistoryWords: Int = 0
    @ObservationIgnored var lastRecordedHistorySeconds: TimeInterval = 0
    @ObservationIgnored var documentKeyterms: [String] = []
    @ObservationIgnored var skippedIndexSet: Set<Int> = []
    nonisolated let importGate = ImportCancelGate()
    @ObservationIgnored var jumpCooldownUntil: Date = .distantPast
    @ObservationIgnored var restartPipelineTask: Task<Void, Never>?
    @ObservationIgnored var cachedLearningReportKey: String = ""
    @ObservationIgnored var cachedLearningReport: LearningIntelligenceReport?
    @ObservationIgnored var lastTriggerAlertDate: Date = .distantPast
    @ObservationIgnored var lastAudioLevelUIUpdateTime: TimeInterval = 0
    @ObservationIgnored var lastGeminiTriggerCheckDate: Date = .distantPast
    @ObservationIgnored var lastGeminiCheckedTranscriptTail: String = ""
    @ObservationIgnored var inFlightTurnAITask: Task<Void, Never>?
    @ObservationIgnored var turnCheckEpoch: UInt64 = 0
    @ObservationIgnored var nameAlertDismissWorkItem: DispatchWorkItem?
    @ObservationIgnored var transientBannerResetWorkItem: DispatchWorkItem?
    @ObservationIgnored var vibrationBurstWorkItems: [DispatchWorkItem] = []
    @ObservationIgnored var recentTriggerWords: [String] = []
    @ObservationIgnored var recentTriggerBufferUpdatedAt: Date = .distantPast
    let classroomAIService = AIWordMeaningService()
    let turnAIClient = CloudAIClient()

    init() {
        self.vocabularyStore = VocabularyStore(persistence: persistence)
        self.settings = persistence.loadSettings()
        self.isAmphitheaterModeEnabled = UserDefaults.standard.bool(forKey: Self.amphitheaterModeEnabledKey)
        self.vocabularyItems = vocabularyStore.loadAll()
        self.readingHistory = persistence.loadHistory()
        self.libraryItems = persistence.loadLibrary()
        self.savedCloudEngineKeys = Set(STTEngineMode.allCases.filter {
            $0.isCloudProvider && KeychainHelper.loadAPIKey(for: $0) != nil
        })
        self.hasDeepgramKey = self.savedCloudEngineKeys.contains(.deepgramCloud)
        self.hasGeminiKey = (KeychainHelper.loadGeminiAPIKey() != nil)
        self.hasGroqKey = (KeychainHelper.loadGroqAPIKey() != nil)
        self.hasCloudflareKey = (KeychainHelper.loadCloudflareAPIToken() != nil && KeychainHelper.loadCloudflareAccountID() != nil)
        syncIdleTimer()

        configureSpeechPipeline()
        configurePiPCallbacks()
        restoreLastOpenedPDFIfAvailable()
        refreshPiPCard()
    }

    // MARK: - Hesaplanan Özellikler
    var activeToken: WordToken? {
        extractedDoc?.tokens[safe: uiSyncedWordIndex]
    }

    var currentPageDisplay: String {
        guard let doc = extractedDoc, let token = activeToken else { return "0 / 0" }
        return "\(token.pageIndex + 1) / \(doc.pageCount)"
    }

    var progressPercentage: Double {
        guard let total = extractedDoc?.tokens.count, total > 0 else { return 0 }
        return min(1.0, Double(currentWordIndex + 1) / Double(total))
    }

    var learningReport: LearningIntelligenceReport {
        let key = "\(learningRefreshToken)|\(extractedDoc?.documentID ?? "")|\(readingHistory.count)|\(vocabularyItems.count)|\(stats.wordsReadInSession)"
        if key == cachedLearningReportKey, let cached = cachedLearningReport {
            return cached
        }
        let fresh = learningStore.generateReport(
            history: readingHistory,
            vocabulary: vocabularyItems,
            currentStats: stats,
            currentDoc: extractedDoc
        )
        cachedLearningReportKey = key
        cachedLearningReport = fresh
        return fresh
    }

    func markLearningWordReviewed(wordKey: String) {
        learningStore.markWordReviewed(wordKey: wordKey)
        learningRefreshToken += 1
    }

    func resetLearningIntelligence() {
        learningStore.resetAllAnalytics()
        learningRefreshToken += 1
    }

    // MARK: - Alt Modül Bağlantıları
    private func configureSpeechPipeline() {
        speechPipeline.onTranscript = { [weak self] transcript, isFinal in
            self?.handleIncomingTranscript(transcript, isFinal: isFinal)
        }
        speechPipeline.onStatusChange = { [weak self] status in
            self?.transientBannerResetWorkItem?.cancel()
            self?.statusBanner = status
        }
        speechPipeline.onAudioLevel = { [weak self] level in
            guard let self, self.isAppInForeground || level == 0.0 else { return }
            let now = CACurrentMediaTime()
            if level == 0.0 || abs(level - self.audioInputLevel) >= 0.04 || (now - self.lastAudioLevelUIUpdateTime) >= 0.066 {
                self.lastAudioLevelUIUpdateTime = now
                self.audioInputLevel = level
            }
        }
        speechPipeline.onSessionRotated = { [weak self] in
            self?.stats.sessionRotationsCount += 1
            self?.matcher.resetTranscriptBuffer()
            self?.pushContextualHints()
            self?.saveProgressNow()
        }
        speechPipeline.onListeningStateChanged = { [weak self] listening in
            guard let self else { return }
            self.isListening = listening
            self.lastWordAdvanceDate = nil
            if listening {
                self.stats.sessionStartPage = (self.activeToken?.pageIndex ?? 0) + 1
                self.startSessionTimer()
            } else {
                self.transientBannerResetWorkItem?.cancel()
                self.stopSessionTimer()
                self.recordCurrentSessionToHistoryIfMeaningful()
                self.saveProgressNow()
            }
            self.syncIdleTimer()
            self.refreshPiPCard()
        }
        speechPipeline.onError = { [weak self] message in
            self?.presentAlert(message)
        }
    }

    private func configurePiPCallbacks() {
        pipManager.onTogglePlayPause = { [weak self] in
            self?.toggleListening()
        }
        pipManager.onSkipWords = { [weak self] delta in
            guard let self else { return }
            self.jumpToWord(index: self.currentWordIndex + delta, announce: false)
        }
        pipManager.isCurrentlyPlayingProvider = { [weak self] in
            guard let self else { return false }
            return self.isListening || self.isSimulating
        }
        pipManager.onPiPStateChanged = { [weak self] active in
            self?.isPiPActive = active
            if active { self?.refreshPiPCard() }
        }
        pipManager.onRestoreToApp = { [weak self] in
            self?.triggerReturnSpotlight()
        }
    }

    // MARK: - Dahili Simülasyon Modu
    func toggleSimulation() {
        if isSimulating { stopSimulation() } else { startSimulation() }
    }

    func startSimulation() {
        guard let doc = extractedDoc, !doc.tokens.isEmpty else {
            presentAlert("Simülasyon için önce bir PDF dosyası seçin.")
            return
        }
        if isListening { stopListening() }

        isSimulating = true
        syncIdleTimer()
        stats.sessionStartPage = (activeToken?.pageIndex ?? 0) + 1
        matcher.resetTranscriptBuffer()
        startSessionTimer()
        statusBanner = "Simülasyon aktif (\(Int(settings.simulatorWPM)) WPM)"

        simulatorService.start(
            tokens: doc.tokens,
            startIndex: currentWordIndex,
            wpm: settings.simulatorWPM,
            skipWords: settings.simulatorSkipWords,
            onTranscript: { [weak self] transcript in
                self?.handleIncomingTranscript(transcript)
            },
            onCompleted: { [weak self] in
                self?.stopSimulation()
                self?.statusBanner = "Simülasyon tamamlandı"
            }
        )
    }

    func stopSimulation() {
        simulatorService.stop()
        isSimulating = false
        syncIdleTimer()
        stopSessionTimer()
        recordCurrentSessionToHistoryIfMeaningful()
        saveProgressNow()
        statusBanner = "Simülasyon durduruldu"
    }

    // MARK: - Oturum Sayacı
    func startSessionTimer() {
        sessionTimer?.invalidate()
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, (self.isListening || self.isSimulating) else { return }
                self.stats.elapsedSeconds += 1
                if self.isListening && self.settings.sttEngine.isCloudProvider {
                    self.cloudUsageStore.recordListeningSeconds(1.0, for: self.settings.sttEngine)
                    self.cloudUsageTick += 1
                }
                if self.isPiPActive { self.refreshPiPCard() }
            }
        }
        if let timer = sessionTimer { RunLoop.main.add(timer, forMode: .common) }
    }

    func stopSessionTimer() {
        sessionTimer?.invalidate()
        sessionTimer = nil
    }


    /// 900+ kişilik yüksek tavanlı ve yankılı amfiler için çekirdeği değiştirmeden açılıp kapatılabilen özel mod.
    /// Açıldığında mevcut ses/eşleştirme ayarlarını yedekler; kapatıldığında önceki kişisel ayarları geri yükler.
    func setAmphitheaterMode(_ enabled: Bool) {
        guard enabled != isAmphitheaterModeEnabled else { return }

        if enabled {
            if let snapshot = try? JSONEncoder().encode(settings) {
                UserDefaults.standard.set(snapshot, forKey: Self.amphitheaterSnapshotKey)
            }
            isAmphitheaterModeEnabled = true
            UserDefaults.standard.set(true, forKey: Self.amphitheaterModeEnabledKey)

            var updated = settings
            updated.classroomModeEnabled = true
            updated.classroomSensitivity = .ultraDistant
            updated.enableHardwareNoiseSuppression = true
            updated.speechTolerance = .articulatory
            updated.customTolerance = Self.amphitheaterToleranceTuning
            updated.wideResyncEnabled = true
            updated.lookaheadWindowSize = 20
            updated.keepScreenAwake = true
            updated.hapticsEnabled = true
            if hasDeepgramKey {
                updated.sttEngine = .deepgramCloud
                updated.deepgramModel = .nova3
            } else {
                updated.preferOnDeviceRecognition = true
            }
            if hasAnyTurnAIKey {
                updated.geminiTriggerAssistEnabled = true
            }
            updateSettings(updated)

            if !updated.parsedTriggerKeywords.isEmpty {
                requestNotificationPermissionIfNeeded()
            }
            if updated.hapticsEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } else {
            isAmphitheaterModeEnabled = false
            UserDefaults.standard.set(false, forKey: Self.amphitheaterModeEnabledKey)

            var restored = settings
            if let data = UserDefaults.standard.data(forKey: Self.amphitheaterSnapshotKey),
               let prev = try? JSONDecoder().decode(AppSettings.self, from: data) {
                restored.classroomModeEnabled = prev.classroomModeEnabled
                restored.classroomSensitivity = prev.classroomSensitivity
                restored.enableHardwareNoiseSuppression = prev.enableHardwareNoiseSuppression
                restored.speechTolerance = prev.speechTolerance
                restored.customTolerance = prev.customTolerance
                restored.wideResyncEnabled = prev.wideResyncEnabled
                restored.lookaheadWindowSize = prev.lookaheadWindowSize
                restored.keepScreenAwake = prev.keepScreenAwake
                restored.hapticsEnabled = prev.hapticsEnabled
                restored.sttEngine = prev.sttEngine
                restored.deepgramModel = prev.deepgramModel
                restored.preferOnDeviceRecognition = prev.preferOnDeviceRecognition
                restored.geminiTriggerAssistEnabled = prev.geminiTriggerAssistEnabled
            }
            UserDefaults.standard.removeObject(forKey: Self.amphitheaterSnapshotKey)
            updateSettings(restored)
        }
    }

    func presentAlert(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}
