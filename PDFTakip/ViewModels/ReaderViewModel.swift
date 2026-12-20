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
    @ObservationIgnored var nameAlertDismissWorkItem: DispatchWorkItem?
    @ObservationIgnored var transientBannerResetWorkItem: DispatchWorkItem?
    @ObservationIgnored var vibrationBurstWorkItems: [DispatchWorkItem] = []
    @ObservationIgnored var recentTriggerWords: [String] = []
    @ObservationIgnored var recentTriggerBufferUpdatedAt: Date = .distantPast
    let classroomAIService = AIWordMeaningService()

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

    // MARK: - PiP Küçük Kart
    func togglePiPMiniCard() {
        refreshPiPCard()
        pipManager.togglePiP()
    }

    func refreshPiPCard() {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else {
            pipManager.updateCard(
                previousWords: "",
                activeWord: "PDF Seçin",
                nextWords: "Başlatınca kelime takibi burada görünür",
                pageInfo: "0 / 0",
                progress: 0.0,
                wpm: 0,
                isListening: false,
                highlightColor: settings.highlightColor.uiColor,
                cardTheme: settings.pipTheme,
                layoutMode: settings.pipLayoutMode
            )
            return
        }

        let idx = max(0, min(currentWordIndex, tokens.count - 1))
        let prevStart = max(0, idx - 4)
        let prevStr = prevStart < idx ? tokens[prevStart..<idx].map(\.rawText).joined(separator: " ") : ""
        let activeStr = tokens[idx].rawText
        let nextEnd = min(tokens.count, idx + 9)
        let nextStr = (idx + 1) < nextEnd ? tokens[(idx + 1)..<nextEnd].map(\.rawText).joined(separator: " ") : ""
        let pageInfo = "\(tokens[idx].pageIndex + 1) / \(extractedDoc?.pageCount ?? 1)"

        pipManager.updateCard(
            previousWords: prevStr,
            activeWord: activeStr,
            nextWords: nextStr,
            pageInfo: pageInfo,
            progress: progressPercentage,
            wpm: stats.wordsPerMinute,
            isListening: isListening || isSimulating,
            highlightColor: settings.highlightColor.uiColor,
            cardTheme: settings.pipTheme,
            layoutMode: settings.pipLayoutMode,
            alertBannerText: isNameAlertActive ? "SIRA SENDE" : (isOffTextSpeechDetected ? "PDF DIŞI KONUŞMA" : nil)
        )
        pipManager.invalidatePlaybackState()
    }

    // MARK: - ScenePhase (Arka Plan / Ön Plan Optimizasyonu)
    func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            let wasBackgrounded = !isAppInForeground
            isAppInForeground = true
            if uiSyncedWordIndex != currentWordIndex {
                uiSyncedWordIndex = currentWordIndex
            }
            if wasBackgrounded && extractedDoc != nil {
                triggerReturnSpotlight()
            }
            speechPipeline.prewarmDeepgramIfNeeded(settings: settings)
        case .inactive, .background:
            isAppInForeground = false
            saveProgressNow()
            persistence.flush()
            learningStore.flushNow()
        @unknown default:
            break
        }
    }


    func syncIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = settings.keepScreenAwake && (isListening || isSimulating)
    }

    // MARK: - Sesli Takip Başlat / Durdur
    func toggleListening() {
        if isListening { stopListening() } else { startListening() }
    }

    func startListening() {
        guard extractedDoc != nil else {
            presentAlert("Lütfen önce bir PDF dosyası seçin.")
            return
        }
        if isSimulating { stopSimulation() }
        if !settings.parsedTriggerKeywords.isEmpty {
            requestNotificationPermissionIfNeeded()
        }
        matcher.resetTranscriptBuffer()
        resetTriggerRollingBuffer()
        let triggerKeyterms = settings.parsedTriggerKeywords
            .flatMap { $0.split(separator: " ").map(String.init) }
            .filter { $0.count >= 3 }
        var combinedKeyterms: [String] = []
        var seenKt = Set<String>()
        for term in Array(triggerKeyterms.prefix(6)) + documentKeyterms {
            let key = term.lowercased()
            if seenKt.insert(key).inserted {
                combinedKeyterms.append(term)
                if combinedKeyterms.count >= 35 { break }
            }
        }
        let combinedHints = Array((Array(triggerKeyterms.prefix(6)) + upcomingWords(limit: 30)).prefix(35))
        speechPipeline.start(
            settings: settings,
            documentKeyterms: combinedKeyterms,
            initialContextualHints: combinedHints
        )
    }

    func stopListening() {
        resetTriggerRollingBuffer()
        speechPipeline.stop(keepSessionForPiP: isPiPActive)
    }

    func stopAllTracking() {
        if isListening { stopListening() }
        if isSimulating { stopSimulation() }
    }


    // MARK: - Kelime Eşleştirme
    private func handleIncomingTranscript(_ transcript: String, isFinal: Bool = true) {
        let pipelineStart = CFAbsoluteTimeGetCurrent()
        guard extractedDoc != nil else { return }
        if Date() < jumpCooldownUntil {
            checkTriggerKeywords(in: transcript, didMatchPDF: false)
            return
        }
        stats.lastTranscriptPreview = String(transcript.suffix(56))
        let wasOffText = isOffTextSpeechDetected
        guard let update = matcher.processTranscript(transcript, isFinal: isFinal) else {
            let nowOffText = (matcher.trackingState == .offTextSpeech)
            if nowOffText != isOffTextSpeechDetected {
                isOffTextSpeechDetected = nowOffText
                if nowOffText && !isNameAlertActive {
                    transientBannerResetWorkItem?.cancel()
                    statusBanner = "PDF dışı konuşma — metne dönülünce devam edecek"
                }
                refreshPiPCard()
            } else if matcher.trackingState == .recoveringFromStall && !isNameAlertActive {
                transientBannerResetWorkItem?.cancel()
                statusBanner = "Konum metinde aranıyor..."
            }
            checkTriggerKeywords(in: transcript, didMatchPDF: false)
            return
        }
        if wasOffText || isOffTextSpeechDetected {
            isOffTextSpeechDetected = false
        }
        if update.wasWideResync && !isNameAlertActive {
            let pageNum = (extractedDoc?.tokens[safe: update.newWordIndex]?.pageIndex ?? 0) + 1
            showTransientTrackingBanner("Konum yeniden yakalandı (Sayfa \(pageNum))")
        } else if wasOffText && !isNameAlertActive {
            showTransientTrackingBanner("Metne dönüldü — takip devam ediyor")
        }
        checkTriggerKeywords(in: transcript, didMatchPDF: true)

        let previousPageIndex = extractedDoc?.tokens[safe: currentWordIndex]?.pageIndex
        currentWordIndex = update.newWordIndex
        if isAppInForeground {
            uiSyncedWordIndex = currentWordIndex
        }
        if pipManager.isPiPActive {
            refreshPiPCard()
        }
        let pipelineMs = (CFAbsoluteTimeGetCurrent() - pipelineStart) * 1000.0
        lastPipelineLatencyMs = pipelineMs
        averagePipelineLatencyMs = averagePipelineLatencyMs == 0 ? pipelineMs : (0.25 * pipelineMs + 0.75 * averagePipelineLatencyMs)

        let now = Date()
        let newPageIndex = extractedDoc?.tokens[safe: update.newWordIndex]?.pageIndex
        if let doc = extractedDoc {
            if let prevDate = lastWordAdvanceDate,
               let activeTok = doc.tokens[safe: update.newWordIndex] {
                let pause = now.timeIntervalSince(prevDate)
                if pause >= 4.0 {
                    learningStore.recordPagePause(
                        documentID: doc.documentID,
                        documentName: doc.fileName,
                        pageNumber: activeTok.pageIndex + 1,
                        pauseSeconds: pause
                    )
                }
            }
            if update.confidence < 0.78, let tok = doc.tokens[safe: update.newWordIndex] {
                learningStore.recordWordDifficulty(token: tok, documentID: doc.documentID, isSkip: false, isLowConfidence: true)
            }
            if !update.wasWideResync {
                for skippedIdx in update.newlySkippedIndices {
                    if let skippedTok = doc.tokens[safe: skippedIdx] {
                        learningStore.recordWordDifficulty(token: skippedTok, documentID: doc.documentID, isSkip: true, isLowConfidence: false)
                    }
                }
            }
        }
        lastWordAdvanceDate = now

        if update.wasWideResync, let token = extractedDoc?.tokens[safe: update.newWordIndex] {
            statusBanner = "Sınıf otomatik yakalandı: S.\(token.pageIndex + 1) • ‘\(token.rawText)’"
        }
        stats.wordsReadInSession += update.newlyAdvancedCount
        stats.lastMatchConfidence = update.confidence
        stats.cumulativeConfidence += update.confidence
        stats.matchEventCount += 1
        stats.rejectedFalseMatches = matcher.rejectedFalseMatchesCount

        if !update.newlySkippedIndices.isEmpty {
            for idx in update.newlySkippedIndices where skippedIndexSet.insert(idx).inserted {
                stats.skippedIndices.append(idx)
            }
        }

        let didChangePage = (previousPageIndex != nil && newPageIndex != nil && previousPageIndex != newPageIndex)
        if !settings.sttEngine.isCloudProvider
            && (didChangePage || (settings.sttEngine == .appleSpeech && currentWordIndex % 8 == 0)) {
            pushContextualHints()
        }
        if didChangePage || now.timeIntervalSince(lastProgressSaveDate) > 15.0 {
            saveProgressNow()
        }
        if let total = extractedDoc?.tokens.count, total > 0, currentWordIndex >= total - 1 {
            if isListening { stopListening() }
            statusBanner = "Belge sonuna ulaşıldı"
        }
    }

    func upcomingWords(limit: Int) -> [String] {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return [] }
        let start = max(0, currentWordIndex)
        let end = min(tokens.count, start + limit)
        guard start < end else { return [] }
        return tokens[start..<end].map(\.rawText)
    }

    func pushContextualHints() {
        speechPipeline.updateContextualHints(upcomingWords(limit: 35))
    }

    // MARK: - Dokunarak Atlama
    func jumpToWord(index: Int, announce: Bool = true) {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return }
        let clamped = max(0, min(index, tokens.count - 1))
        currentWordIndex = clamped
        uiSyncedWordIndex = clamped
        lastWordAdvanceDate = nil
        jumpCooldownUntil = Date().addingTimeInterval(0.35)
        matcher.jump(to: clamped)
        isOffTextSpeechDetected = false
        pushContextualHints()
        saveProgressNow()
        refreshPiPCard()

        if settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        if announce {
            let token = tokens[clamped]
            statusBanner = "Başlangıç: S.\(token.pageIndex + 1) • ‘\(token.rawText)’"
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
            if hasGeminiKey {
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
