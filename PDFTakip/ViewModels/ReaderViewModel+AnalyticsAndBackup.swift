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
            settings.deepgramModel != newSettings.deepgramModel
        )
        let wasListening = isListening

        settings = newSettings
        persistence.saveSettings(newSettings)
        syncIdleTimer()
        refreshPiPCard()

        matcher.updateOptions(
            lookahead: newSettings.lookaheadWindowSize,
            classroomMode: newSettings.classroomModeEnabled,
            wideResyncEnabled: newSettings.wideResyncEnabled,
            speechTolerance: newSettings.speechTolerance,
            toleranceTuning: newSettings.customTolerance
        )

        if languageChanged, let doc = extractedDoc {
            matcher.configure(
                tokens: doc.tokens,
                startIndex: currentWordIndex,
                lookaheadWindow: newSettings.lookaheadWindowSize,
                classroomMode: newSettings.classroomModeEnabled,
                wideResyncEnabled: newSettings.wideResyncEnabled,
                speechTolerance: newSettings.speechTolerance,
                toleranceTuning: newSettings.customTolerance,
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

    @discardableResult
    func saveDeepgramKey(_ key: String) -> Bool {
        let ok = KeychainHelper.saveDeepgramAPIKey(key)
        hasDeepgramKey = (KeychainHelper.loadDeepgramAPIKey() != nil)
        return ok
    }

    func deleteDeepgramKey() {
        KeychainHelper.deleteDeepgramAPIKey()
        hasDeepgramKey = false
        if settings.sttEngine == .deepgramCloud {
            var updated = settings
            updated.sttEngine = .appleAnalyzer
            updateSettings(updated)
        }
    }

    @discardableResult
    func saveGeminiKey(_ key: String) -> Bool {
        let ok = KeychainHelper.saveGeminiAPIKey(key)
        hasGeminiKey = (KeychainHelper.loadGeminiAPIKey() != nil)
        return ok
    }

    func deleteGeminiKey() {
        KeychainHelper.deleteGeminiAPIKey()
        hasGeminiKey = false
        if settings.geminiTriggerAssistEnabled || settings.autoFetchAIMeaning {
            var updated = settings
            updated.geminiTriggerAssistEnabled = false
            updated.autoFetchAIMeaning = false
            updateSettings(updated)
        }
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

    func importBackup(from url: URL) {
        do {
            let payload = try persistence.importBackup(from: url)
            settings = payload.settings
            vocabularyItems = payload.vocabulary
            readingHistory = payload.history
            if let telemetry = payload.learningTelemetry {
                try learningStore.restoreDataSync(telemetry)
                learningRefreshToken += 1
            }
            syncIdleTimer()
            if let doc = extractedDoc, let saved = payload.progressMap[doc.documentID] {
                jumpToWord(index: saved.currentWordIndex, announce: false)
            }
            statusBanner = "Yedek başarıyla geri yüklendi"
        } catch {
            presentAlert("Yedek geri yüklenemedi: \(error.localizedDescription)")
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
            toleranceTuning: settings.customTolerance,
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
            let result = await speechPipeline.runDiagnosticTest(settings: currentSettings) { [weak self] asyncUpdate in
                self?.sttTestResult = asyncUpdate
            }
            self.sttTestResult = result
            self.isTestingSTT = false
        }
    }

}
