import Foundation
import UIKit

/// Kalıcılık, ayarlar, okuma geçmişi, JSON yedekleme/geri yükleme, kelime defteri ve STT tanı testi.
extension ReaderViewModel {
    // MARK: - Kalıcılık & Ayarlar
    func saveProgressNow() {
        guard let doc = extractedDoc, !doc.tokens.isEmpty else { return }
        let clamped = max(0, min(currentWordIndex, doc.tokens.count - 1))
        let progress = SavedReadingProgress(
            documentID: doc.documentID,
            fileName: doc.fileName,
            currentWordIndex: clamped,
            currentPageIndex: doc.tokens[clamped].pageIndex,
            totalWordsRead: stats.wordsReadInSession,
            lastUpdated: Date()
        )
        let wordPreview = doc.tokens[clamped].rawText
        let pageIdx = doc.tokens[clamped].pageIndex
        persistence.saveProgress(progress)
        persistence.updateLibraryProgress(
            documentID: doc.documentID,
            pageIndex: pageIdx,
            wordIndex: clamped,
            wordPreview: wordPreview,
            totalWordCount: doc.tokens.count,
            pageCount: doc.pageCount
        )
        if let idx = libraryItems.firstIndex(where: { $0.documentID == doc.documentID }) {
            libraryItems[idx].currentPageIndex = pageIdx
            libraryItems[idx].currentWordIndex = clamped
            libraryItems[idx].currentWordPreview = wordPreview
            libraryItems[idx].lastOpenedAt = progress.lastUpdated
        }
        lastProgressSaveDate = Date()
    }

    func updateSettings(_ newSettings: AppSettings) {
        let languageChanged = (settings.speechLanguage != newSettings.speechLanguage)
        let audioPipelineChanged = (
            settings.sttEngine != newSettings.sttEngine ||
            settings.speechLanguage != newSettings.speechLanguage ||
            settings.classroomModeEnabled != newSettings.classroomModeEnabled ||
            settings.classroomSensitivity != newSettings.classroomSensitivity ||
            settings.enableHardwareNoiseSuppression != newSettings.enableHardwareNoiseSuppression ||
            settings.preferOnDeviceRecognition != newSettings.preferOnDeviceRecognition ||
            settings.requireOnDeviceRecognition != newSettings.requireOnDeviceRecognition ||
            settings.deepgramModel != newSettings.deepgramModel
        )
        let wasListening = isListening

        settings = newSettings
        persistence.saveSettings(newSettings)
        speechPipeline.syncActiveSettings(newSettings)
        syncIdleTimer()
        refreshPiPCard()

        matcher.updateOptions(
            lookahead: newSettings.lookaheadWindowSize,
            classroomMode: newSettings.classroomModeEnabled,
            wideResyncEnabled: newSettings.wideResyncEnabled,
            speechTolerance: newSettings.speechTolerance,
            toleranceTuning: newSettings.effectiveToleranceTuning
        )

        if languageChanged, let doc = extractedDoc {
            matcher.configure(
                tokens: doc.tokens,
                startIndex: currentWordIndex,
                lookaheadWindow: newSettings.lookaheadWindowSize,
                classroomMode: newSettings.classroomModeEnabled,
                wideResyncEnabled: newSettings.wideResyncEnabled,
                speechTolerance: newSettings.speechTolerance,
                toleranceTuning: newSettings.effectiveToleranceTuning,
                localeIdentifier: newSettings.speechLanguage.rawValue
            )
        }

        if wasListening && audioPipelineChanged {
            restartPipelineTask?.cancel()
            stopListening()
            restartPipelineTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 180_000_000)
                guard !Task.isCancelled else { return }
                self?.startListening()
            }
        }
    }

    func hasAPIKey(for engine: STTEngineMode) -> Bool {
        guard engine.isCloudProvider else { return true }
        return savedCloudEngineKeys.contains(engine)
    }

    @discardableResult
    func saveAPIKey(_ key: String, for engine: STTEngineMode) -> Bool {
        guard engine.isCloudProvider else { return false }
        let ok = KeychainHelper.saveAPIKey(key, for: engine)
        let exists = (KeychainHelper.loadAPIKey(for: engine) != nil)
        if exists {
            savedCloudEngineKeys.insert(engine)
        } else {
            savedCloudEngineKeys.remove(engine)
        }
        hasDeepgramKey = savedCloudEngineKeys.contains(.deepgramCloud)
        liveQuotaInfo = nil
        liveQuotaError = nil
        return ok
    }

    func deleteAPIKey(for engine: STTEngineMode) {
        guard engine.isCloudProvider else { return }
        KeychainHelper.deleteAPIKey(for: engine)
        savedCloudEngineKeys.remove(engine)
        hasDeepgramKey = savedCloudEngineKeys.contains(.deepgramCloud)
        liveQuotaInfo = nil
        liveQuotaError = nil
        if settings.sttEngine == engine {
            var updated = settings
            updated.sttEngine = .appleAnalyzer
            updateSettings(updated)
        }
    }

    func saveAzureRegion(_ region: String) {
        KeychainHelper.saveAzureRegion(region)
        azureRegion = KeychainHelper.loadAzureRegion()
    }

    func setSpendingLimitUSD(_ limit: Double, for engine: STTEngineMode) {
        cloudUsageStore.setSpendingLimitUSD(limit, for: engine)
        cloudUsageTick += 1
    }

    func resetCloudUsage(for engine: STTEngineMode) {
        cloudUsageStore.resetUsage(for: engine)
        cloudUsageTick += 1
    }

    func refreshLiveQuota(for engine: STTEngineMode) {
        guard !isFetchingLiveQuota else { return }
        guard let key = KeychainHelper.loadAPIKey(for: engine), !key.isEmpty else {
            liveQuotaError = "\(engine.shortDisplayName) için önce API anahtarı kaydet."
            return
        }
        isFetchingLiveQuota = true
        liveQuotaError = nil
        Task {
            let result = await CloudSTTUsageStore.fetchLiveQuota(for: engine, apiKey: key)
            switch result {
            case .success(let info):
                self.liveQuotaInfo = info
                self.liveQuotaError = nil
            case .failure(let error):
                self.liveQuotaInfo = nil
                self.liveQuotaError = error.localizedDescription
            }
            self.isFetchingLiveQuota = false
        }
    }

    @discardableResult
    func saveDeepgramKey(_ key: String) -> Bool {
        saveAPIKey(key, for: .deepgramCloud)
    }

    func deleteDeepgramKey() {
        deleteAPIKey(for: .deepgramCloud)
    }

    private func invalidateTurnAIKeyCache() {
        let client = turnAIClient
        Task {
            await client.invalidateKeyCache()
        }
    }

    @discardableResult
    func saveGeminiKey(_ key: String) -> Bool {
        let ok = KeychainHelper.saveGeminiAPIKey(key)
        hasGeminiKey = (KeychainHelper.loadGeminiAPIKey() != nil)
        invalidateTurnAIKeyCache()
        return ok
    }

    func deleteGeminiKey() {
        KeychainHelper.deleteGeminiAPIKey()
        hasGeminiKey = false
        invalidateTurnAIKeyCache()
        let shouldDisableTurnAssist = settings.geminiTriggerAssistEnabled && !hasAnyTurnAIKey
        if shouldDisableTurnAssist || settings.autoFetchAIMeaning {
            var updated = settings
            if shouldDisableTurnAssist {
                updated.geminiTriggerAssistEnabled = false
            }
            updated.autoFetchAIMeaning = false
            updateSettings(updated)
        }
    }

    @discardableResult
    func saveGroqKey(_ key: String) -> Bool {
        let ok = KeychainHelper.saveGroqAPIKey(key)
        hasGroqKey = (KeychainHelper.loadGroqAPIKey() != nil)
        invalidateTurnAIKeyCache()
        return ok
    }

    func deleteGroqKey() {
        KeychainHelper.deleteGroqAPIKey()
        hasGroqKey = false
        invalidateTurnAIKeyCache()
        if settings.geminiTriggerAssistEnabled && !hasAnyTurnAIKey {
            var updated = settings
            updated.geminiTriggerAssistEnabled = false
            updateSettings(updated)
        }
    }

    @discardableResult
    func saveCloudflareCredentials(token: String, accountID: String) -> Bool {
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanAccount = accountID.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowedID = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        guard !cleanToken.isEmpty,
              !cleanAccount.isEmpty,
              cleanAccount.count <= 64,
              cleanAccount.unicodeScalars.allSatisfy({ allowedID.contains($0) }) else { return false }
        let okToken = KeychainHelper.saveCloudflareAPIToken(cleanToken)
        let okAccount = KeychainHelper.saveCloudflareAccountID(cleanAccount)
        hasCloudflareKey = (KeychainHelper.loadCloudflareAPIToken() != nil && KeychainHelper.loadCloudflareAccountID() != nil)
        invalidateTurnAIKeyCache()
        return okToken && okAccount
    }

    func deleteCloudflareCredentials() {
        KeychainHelper.deleteCloudflareAPIToken()
        KeychainHelper.deleteCloudflareAccountID()
        hasCloudflareKey = false
        invalidateTurnAIKeyCache()
        if settings.geminiTriggerAssistEnabled && !hasAnyTurnAIKey {
            var updated = settings
            updated.geminiTriggerAssistEnabled = false
            updateSettings(updated)
        }
    }

    func loadSavedCloudflareAccountID() -> String {
        KeychainHelper.loadCloudflareAccountID() ?? ""
    }

    // MARK: - Kelime Defteri & Yapay Zeka (VocabularyStore'a devredildi)
    func addVocabularyItem(token: WordToken, note: String) {
        guard let doc = extractedDoc else { return }
        vocabularyItems = vocabularyStore.add(token: token, note: note, document: doc, currentItems: vocabularyItems)
    }

    func deleteVocabularyItems(at offsets: IndexSet) {
        vocabularyItems = vocabularyStore.delete(at: offsets, currentItems: vocabularyItems)
    }

    func exportVocabularyText() -> String {
        vocabularyStore.exportText(items: vocabularyItems)
    }

    func sentenceContext(for token: WordToken) -> String {
        extractedDoc?.sentenceContext(for: token) ?? token.rawText
    }

    func explainWordWithAI(_ token: WordToken) async throws -> String {
        try await vocabularyStore.explainWithAI(token: token, inSentence: sentenceContext(for: token))
    }

    func openWordLookup(for token: WordToken) {
        if let docID = extractedDoc?.documentID {
            learningStore.recordWordLookup(token: token, documentID: docID)
            learningRefreshToken += 1
        }
        selectedTokenForVocab = token
    }

    func openAIWordLookupForActiveWord() {
        guard let token = activeToken else { return }
        if let docID = extractedDoc?.documentID {
            learningStore.recordWordLookup(token: token, documentID: docID)
            learningRefreshToken += 1
        }
        selectedTokenForVocab = token
    }

    func recordCurrentSessionToHistoryIfMeaningful() {
        let deltaWords = stats.wordsReadInSession - lastRecordedHistoryWords
        let deltaSeconds = stats.elapsedSeconds - lastRecordedHistorySeconds
        guard deltaWords >= 10, let doc = extractedDoc else { return }

        let endPage = (activeToken?.pageIndex ?? 0) + 1
        let deltaWPM = deltaSeconds >= 5 ? Int((Double(deltaWords) / (deltaSeconds / 60.0)).rounded()) : stats.wordsPerMinute
        let record = ReadingSessionRecord(
            documentName: doc.fileName,
            wordsRead: deltaWords,
            durationSeconds: max(1, deltaSeconds),
            averageWPM: deltaWPM,
            averageConfidence: stats.averageMatchConfidence,
            startPage: min(stats.sessionStartPage, endPage),
            endPage: max(stats.sessionStartPage, endPage)
        )
        lastRecordedHistoryWords = stats.wordsReadInSession
        lastRecordedHistorySeconds = stats.elapsedSeconds
        readingHistory = persistence.appendHistory(record)
        learningStore.recordDailyReading(words: deltaWords, seconds: max(1, deltaSeconds))
        learningRefreshToken += 1
    }

    func clearReadingHistory() {
        persistence.clearHistory()
        readingHistory = []
    }

    func exportBackupDocument() -> BackupExportDocument {
        persistence.flush()
        learningStore.flushNow()
        return BackupExportDocument(data: persistence.exportBackupData(learningTelemetry: learningStore.snapshotData()))
    }

    struct BackupImportSummary {
        let historyCount: Int
        let vocabularyCount: Int
        let progressCount: Int
    }

    @discardableResult
    func importBackup(from url: URL) -> Result<BackupImportSummary, Error> {
        do {
            // Ayrı öğrenme kuyruğunun eski bir snapshot ile yedeği ezmesini engelle.
            learningStore.flushNow()
            let payload = try persistence.importBackup(from: url)
            settings = payload.settings
            vocabularyItems = payload.vocabulary
            readingHistory = payload.history
            if let telemetry = payload.learningTelemetry {
                learningStore.adoptRestoredData(telemetry)
                learningRefreshToken += 1
            }
            syncIdleTimer()
            if let doc = extractedDoc, let saved = payload.progressMap[doc.documentID] {
                jumpToWord(index: saved.currentWordIndex, announce: false)
            }
            statusBanner = "Yedek başarıyla geri yüklendi"
            return .success(
                BackupImportSummary(
                    historyCount: payload.history.count,
                    vocabularyCount: payload.vocabulary.count,
                    progressCount: payload.progressMap.count
                )
            )
        } catch {
            presentAlert("Yedek geri yüklenemedi: \(error.localizedDescription)")
            return .failure(error)
        }
    }

    func resetSessionStats() {
        stats = SessionStats()
        lastRecordedHistoryWords = 0
        lastRecordedHistorySeconds = 0
        lastWordAdvanceDate = nil
        skippedIndexSet.removeAll()
    }

    func skipFailedOCRPage(_ pageIndex: Int) {
        guard let doc = extractedDoc else { return }
        let updated = doc.skippingFailedOCRPage(pageIndex)
        extractedDoc = updated
        pendingFailedOCRPages = updated.failedOCRPages
        extractor.saveCachedOCRTokens(
            updated.tokens,
            failedOCRPages: updated.failedOCRPages,
            documentID: updated.documentID,
            localeIdentifier: settings.speechLanguage.rawValue
        )
        statusBanner = "Sayfa \(pageIndex + 1) atlandı"
    }

    func applyManualText(_ text: String, forPageIndex pageIndex: Int) {
        guard let doc = extractedDoc else { return }
        let updated = doc.addingManualText(
            text,
            forPageIndex: pageIndex,
            localeIdentifier: settings.speechLanguage.rawValue
        )
        extractedDoc = updated
        pendingFailedOCRPages = updated.failedOCRPages
        let clampedIndex = min(currentWordIndex, max(0, updated.tokens.count - 1))
        currentWordIndex = clampedIndex
        uiSyncedWordIndex = clampedIndex
        matcher.configure(
            tokens: updated.tokens,
            startIndex: clampedIndex,
            lookaheadWindow: settings.lookaheadWindowSize,
            classroomMode: settings.classroomModeEnabled,
            wideResyncEnabled: settings.wideResyncEnabled,
            speechTolerance: settings.speechTolerance,
            toleranceTuning: settings.effectiveToleranceTuning,
            localeIdentifier: settings.speechLanguage.rawValue
        )
        // F-01: Manuel OCR düzeltmesini kalıcı OCR önbelleğine yaz (kapat-aç sonrası korunur)
        extractor.saveCachedOCRTokens(
            updated.tokens,
            failedOCRPages: updated.failedOCRPages,
            documentID: updated.documentID,
            localeIdentifier: settings.speechLanguage.rawValue
        )
        statusBanner = "Sayfa \(pageIndex + 1) için manuel metin kalıcı olarak eklendi"
    }

    func testSelectedSTTEngine() {
        guard !isTestingSTT else { return }
        isTestingSTT = true
        sttTestResult = "Mikrofon ve motor kontrol ediliyor..."
        let currentSettings = settings
        Task {
            let result = await speechPipeline.runDiagnosticTest(settings: currentSettings)
            self.sttTestResult = result
            self.isTestingSTT = false
        }
    }

}
