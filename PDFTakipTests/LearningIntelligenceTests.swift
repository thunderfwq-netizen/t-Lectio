import XCTest
import CoreGraphics
@testable import PDFTakip

final class LearningIntelligenceTests: XCTestCase {

    private func makeToken(_ word: String, index: Int = 0, page: Int = 0) -> WordToken {
        WordToken(
            id: index, index: index, pageIndex: page,
            rawText: word, normalizedText: TextNormalizer.normalizeWord(word),
            bounds: .zero, sentenceIndex: -1
        )
    }

    func testWordDifficultyAndReviewScheduling() {
        let store = LearningIntelligenceStore()
        let backup = store.snapshotData()
        defer {
            store.restoreData(backup)
            store.flushNow()
        }

        store.resetAllAnalytics()
        let tok = makeToken("müteessir", index: 12, page: 2)
        store.recordWordDifficulty(token: tok, documentID: "doc1", isSkip: true, isLowConfidence: false)
        store.recordWordLookup(token: tok, documentID: "doc1")
        store.flushNow()

        let report = store.generateReport(history: [], vocabulary: [], currentStats: SessionStats(), currentDoc: nil)
        XCTAssertTrue(report.struggledWords.contains(where: { $0.id == "müteessir" }))

        store.markWordReviewed(wordKey: "müteessir")
        store.flushNow()
        let after = store.snapshotData()
        XCTAssertEqual(after.words["müteessir"]?.reviewStage, 1)
    }

    func testPagePauseIgnoresOutliersAndRecordsValidPauses() {
        let store = LearningIntelligenceStore()
        let backup = store.snapshotData()
        defer {
            store.restoreData(backup)
            store.flushNow()
        }

        store.resetAllAnalytics()
        // 180 sn üstü aşırı bekleme (örn: 999 sn) kasıtlı olarak yok sayılmalı
        store.recordPagePause(documentID: "doc1", documentName: "kitap.pdf", pageNumber: 4, pauseSeconds: 999.0)
        store.flushNow()
        XCTAssertNil(store.snapshotData().pagePauses["doc1_4"], "180 sn üstü bekleme kaydedilmemeli")

        // Geçerli (4–180 sn) duraklama doğru anahtarla ("doc1_4") kaydedilmeli
        store.recordPagePause(documentID: "doc1", documentName: "kitap.pdf", pageNumber: 4, pauseSeconds: 12.5)
        store.flushNow()
        let pageStat = store.snapshotData().pagePauses["doc1_4"]
        XCTAssertNotNil(pageStat)
        XCTAssertEqual(pageStat?.totalPauseSeconds ?? 0, 12.5, accuracy: 0.01)
    }

    func testDailyReadingAccumulatesDeltaWords() {
        let store = LearningIntelligenceStore()
        let backup = store.snapshotData()
        defer {
            store.restoreData(backup)
            store.flushNow()
        }

        store.resetAllAnalytics()
        store.recordDailyReading(words: 120, seconds: 50)
        store.recordDailyReading(words: 80, seconds: 30)
        store.flushNow()

        let snap = store.snapshotData()
        let totalWords = snap.dailyActivity.values.reduce(0) { $0 + $1.wordsRead }
        XCTAssertEqual(totalWords, 200)
    }

    func testWordCapEnforcedAt1500() {
        let store = LearningIntelligenceStore()
        let backup = store.snapshotData()
        defer {
            store.restoreData(backup)
            store.flushNow()
        }

        store.resetAllAnalytics()
        for i in 0..<1550 {
            store.recordWordDifficulty(token: makeToken("kelime\(i)", index: i), documentID: "docCap", isSkip: true, isLowConfidence: false)
        }
        store.flushNow()

        let snap = store.snapshotData()
        XCTAssertLessThanOrEqual(snap.words.count, 1500, "Sözlük boyutu 1.500 kelime tavanını aşmamalı")
    }

    func testGenerateReportEmptyStateDoesNotCrash() {
        let store = LearningIntelligenceStore()
        let backup = store.snapshotData()
        defer {
            store.restoreData(backup)
            store.flushNow()
        }

        store.resetAllAnalytics()
        let report = store.generateReport(history: [], vocabulary: [], currentStats: SessionStats(), currentDoc: nil)
        XCTAssertGreaterThanOrEqual(report.estimatedComprehensionPercent, 0)
        XCTAssertLessThanOrEqual(report.estimatedComprehensionPercent, 100)
    }
}
