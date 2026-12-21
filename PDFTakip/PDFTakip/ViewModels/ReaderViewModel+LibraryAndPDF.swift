import Foundation
import SwiftUI
import UIKit
@preconcurrency import PDFKit

/// PDF içe aktarma, çoklu kütüphane yönetimi, oturum geri yükleme ve manuel OCR sorumlulukları.
extension ReaderViewModel {
    // MARK: - PDF Yükleme (Metin + Otomatik Cihaz İçi Vision OCR)
    func cancelPDFImport() {
        importGate.cancel()
        isImportingPDF = false
        statusBanner = "PDF tarama iptal edildi"
    }


    func importPDF(from url: URL) {
        stopAllTracking()
        let myGen = importGate.beginNewImport()
        let gate = self.importGate
        isImportingPDF = true
        statusBanner = "PDF çözümleniyor..."

        let localeID = settings.speechLanguage.rawValue
        let ext = self.extractor
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let extracted = try ext.importAndExtract(
                    from: url,
                    localeIdentifier: localeID,
                    shouldCancel: { !gate.isActive(myGen) },
                    onStatusUpdate: { [weak self] progressMsg in
                        DispatchQueue.main.async {
                            guard let self, gate.isActive(myGen) else { return }
                            self.statusBanner = progressMsg
                        }
                    }
                )
                guard gate.isActive(myGen) else { return }
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    let pdf = PDFDocument(url: extracted.localURL)
                    self.isImportingPDF = false
                    self.applyLoadedDocument(extracted, pdf: pdf)
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    self.isImportingPDF = false
                    if (error as? PDFExtractionError) != .cancelled {
                        self.statusBanner = "PDF yüklenemedi"
                        self.presentAlert(error.localizedDescription)
                    } else {
                        self.statusBanner = "PDF tarama iptal edildi"
                    }
                }
            }
        }
    }

    /// Tekli veya çoklu PDF seçimini kütüphaneye kaydeder; 2+ PDF seçildiyse hepsini ekleyip Kütüphane seçim ekranını açar.
    func importPDFs(from urls: [URL]) {
        guard !urls.isEmpty else { return }
        if urls.count == 1 {
            importPDF(from: urls[0])
            return
        }

        saveProgressNow()
        stopAllTracking()
        let myGen = importGate.beginNewImport()
        let gate = self.importGate
        isImportingPDF = true
        statusBanner = "\(urls.count) PDF kütüphaneye ekleniyor..."

        let localeID = settings.speechLanguage.rawValue
        let ext = self.extractor
        let store = self.persistence
        Task.detached(priority: .userInitiated) { [weak self] in
            var importedCount = 0
            var failedNames: [String] = []
            for (offset, url) in urls.enumerated() {
                guard gate.isActive(myGen) else { return }
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    self.statusBanner = "PDF ekleniyor (\(offset + 1)/\(urls.count)): \(url.lastPathComponent)"
                }
                do {
                    let extracted = try ext.importAndExtract(
                        from: url,
                        localeIdentifier: localeID,
                        shouldCancel: { !gate.isActive(myGen) }
                    )
                    let saved = store.loadProgress(for: extracted.documentID)
                    let resumeIdx = min(saved?.currentWordIndex ?? 0, max(0, extracted.tokens.count - 1))
                    let resumePage = extracted.tokens[safe: resumeIdx]?.pageIndex ?? 0
                    let resumeWord = extracted.tokens[safe: resumeIdx]?.rawText ?? ""
                    let item = LibraryDocumentItem(
                        documentID: extracted.documentID,
                        fileName: extracted.fileName,
                        relativePath: store.relativeDocumentsPath(for: extracted.localURL),
                        pageCount: extracted.pageCount,
                        totalWordCount: extracted.tokens.count,
                        addedAt: Date(),
                        lastOpenedAt: Date(),
                        currentPageIndex: resumePage,
                        currentWordIndex: resumeIdx,
                        currentWordPreview: resumeWord
                    )
                    _ = store.upsertLibraryItem(item)
                    importedCount += 1
                } catch {
                    if (error as? PDFExtractionError) == .cancelled { return }
                    failedNames.append(url.lastPathComponent)
                }
            }

            let updatedLibrary = store.loadLibrary()
            DispatchQueue.main.async {
                guard let self, gate.isActive(myGen) else { return }
                self.isImportingPDF = false
                self.libraryItems = updatedLibrary
                if importedCount > 0 {
                    self.statusBanner = "\(importedCount) PDF kütüphaneye kaydedildi"
                    self.showLibrarySheet = true
                } else {
                    self.statusBanner = "PDF'ler eklenemedi"
                }
                if !failedNames.isEmpty {
                    self.presentAlert("Bazı PDF'ler eklenemedi: \(failedNames.joined(separator: ", "))")
                }
            }
        }
    }

    func openLibraryDocument(_ item: LibraryDocumentItem) {
        if extractedDoc?.documentID == item.documentID {
            return
        }
        guard FileManager.default.fileExists(atPath: item.resolvedURL.path) else {
            extractor.removeCachedOCRTokens(documentID: item.documentID)
        libraryItems = persistence.deleteLibraryItem(documentID: item.documentID)
            presentAlert("Bu PDF dosyası cihazda bulunamadı ve kütüphaneden kaldırıldı.")
            return
        }

        saveProgressNow()
        stopAllTracking()
        let myGen = importGate.beginNewImport()
        let gate = self.importGate
        isImportingPDF = true
        statusBanner = "\(item.displayTitle) açılıyor..."

        let localeID = settings.speechLanguage.rawValue
        let ext = self.extractor
        let targetURL = item.resolvedURL
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let extracted = try ext.extractFromLocalURL(
                    targetURL,
                    documentID: item.documentID,
                    fileName: item.fileName,
                    localeIdentifier: localeID,
                    shouldCancel: { !gate.isActive(myGen) },
                    onStatusUpdate: { [weak self] progressMsg in
                        DispatchQueue.main.async {
                            guard let self, gate.isActive(myGen) else { return }
                            self.statusBanner = progressMsg
                        }
                    }
                )
                guard gate.isActive(myGen) else { return }
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    let pdf = PDFDocument(url: extracted.localURL)
                    self.isImportingPDF = false
                    self.applyLoadedDocument(extracted, pdf: pdf)
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    self.isImportingPDF = false
                    if (error as? PDFExtractionError) != .cancelled {
                        self.statusBanner = "PDF açılamadı"
                        self.presentAlert(error.localizedDescription)
                    }
                }
            }
        }
    }

    func openLibraryDocumentFromStart(_ item: LibraryDocumentItem) {
        if extractedDoc?.documentID == item.documentID {
            jumpToWord(index: 0, announce: true)
            return
        }
        persistence.saveProgress(SavedReadingProgress(
            documentID: item.documentID,
            fileName: item.fileName,
            currentWordIndex: 0,
            currentPageIndex: 0,
            totalWordsRead: 0,
            lastUpdated: Date()
        ))
        persistence.flush()
        if let idx = libraryItems.firstIndex(where: { $0.documentID == item.documentID }) {
            var resetItem = libraryItems[idx]
            resetItem.currentPageIndex = 0
            resetItem.currentWordIndex = 0
            resetItem.currentWordPreview = ""
            libraryItems = persistence.upsertLibraryItem(resetItem)
        }
        openLibraryDocument(item)
    }

    func syncCurrentWordForModeSwitch() {
        guard extractedDoc != nil else { return }
        if uiSyncedWordIndex != currentWordIndex {
            uiSyncedWordIndex = currentWordIndex
        }
    }

    func deleteLibraryDocument(_ item: LibraryDocumentItem) {
        // O7: Uçuştaki açma/OCR işleminin silinen belgeyi geri eklemesini engelle
        importGate.cancel()
        if extractedDoc?.documentID == item.documentID {
            stopAllTracking()
            extractedDoc = nil
        matcher.resetTranscriptBuffer()
            pdfDocument = nil
            currentWordIndex = 0
            uiSyncedWordIndex = 0
            pendingFailedOCRPages = []
            statusBanner = "PDF seçin ve okumaya başlayın"
            refreshPiPCard()
        }
        libraryItems = persistence.deleteLibraryItem(documentID: item.documentID)
    }

    func restoreLastOpenedPDFIfAvailable() {
        guard let last = persistence.loadLastOpenedDocument() else { return }
        guard FileManager.default.fileExists(atPath: last.url.path) else {
            statusBanner = "Son açılan PDF bulunamadı; yeni bir PDF seçebilirsiniz"
            return
        }
        let myGen = importGate.currentGeneration()
        let gate = self.importGate
        let localeID = settings.speechLanguage.rawValue
        let ext = self.extractor
        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let extracted = try ext.extractFromLocalURL(
                    last.url,
                    documentID: last.documentID,
                    fileName: last.fileName,
                    localeIdentifier: localeID
                )
                DispatchQueue.main.async {
                    guard let self, gate.isActive(myGen) else { return }
                    let pdf = PDFDocument(url: extracted.localURL)
                    self.applyLoadedDocument(extracted, pdf: pdf)
                }
            } catch {
                DispatchQueue.main.async {
                    self?.statusBanner = "Önceki PDF geri yüklenemedi; yeni bir PDF seçebilirsiniz"
                }
            }
        }
    }

    func applyLoadedDocument(_ doc: ExtractedPDFDocument, pdf: PDFDocument?) {
        extractedDoc = doc
        pdfDocument = pdf
        pendingFailedOCRPages = doc.failedOCRPages
        documentKeyterms = TextNormalizer.extractKeyterms(from: doc.tokens, limit: 35)
        speechPipeline.prewarmDeepgramIfNeeded(settings: settings)
        persistence.saveLastOpenedDocument(documentID: doc.documentID, fileName: doc.fileName, localURL: doc.localURL)

        let saved = persistence.loadProgress(for: doc.documentID)
        let resumeIndex = min(saved?.currentWordIndex ?? 0, max(0, doc.tokens.count - 1))

        currentWordIndex = resumeIndex
        uiSyncedWordIndex = resumeIndex
        stats = SessionStats()
        lastRecordedHistoryWords = 0
        lastRecordedHistorySeconds = 0
        lastWordAdvanceDate = nil
        skippedIndexSet.removeAll()

        matcher.configure(
            tokens: doc.tokens,
            startIndex: resumeIndex,
            lookaheadWindow: settings.lookaheadWindowSize,
            classroomMode: settings.classroomModeEnabled,
            wideResyncEnabled: settings.wideResyncEnabled,
            speechTolerance: settings.speechTolerance,
            toleranceTuning: settings.effectiveToleranceTuning,
            localeIdentifier: settings.speechLanguage.rawValue
        )

        let resumePage = doc.tokens[safe: resumeIndex]?.pageIndex ?? 0
        let resumeWord = doc.tokens[safe: resumeIndex]?.rawText ?? ""
        let libraryItem = LibraryDocumentItem(
            documentID: doc.documentID,
            fileName: doc.fileName,
            relativePath: persistence.relativeDocumentsPath(for: doc.localURL),
            pageCount: doc.pageCount,
            totalWordCount: doc.tokens.count,
            addedAt: Date(),
            lastOpenedAt: Date(),
            currentPageIndex: resumePage,
            currentWordIndex: resumeIndex,
            currentWordPreview: resumeWord
        )
        libraryItems = persistence.upsertLibraryItem(libraryItem)

        if resumeIndex > 0 {
            statusBanner = "Kaldığınız yerden devam: Sayfa \(resumePage + 1) • ‘\(resumeWord)’"
        } else {
            statusBanner = "\(doc.fileName) hazır (\(doc.tokens.count) kelime)"
        }
        refreshPiPCard()
    }

}
