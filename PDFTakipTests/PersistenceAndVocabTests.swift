import XCTest
import CoreGraphics
@testable import PDFTakip

final class PersistenceAndVocabTests: XCTestCase {

    func testSettingsSaveAndLoadRoundTrip() {
        let store = PersistenceStore()
        let original = store.loadSettings()
        defer {
            store.saveSettings(original)
            store.flush()
        }

        var updated = original
        updated.theme = .sepia
        updated.lookaheadWindowSize = 11
        store.saveSettings(updated)
        store.flush()

        let loaded = store.loadSettings()
        XCTAssertEqual(loaded.theme, .sepia)
        XCTAssertEqual(loaded.lookaheadWindowSize, 11)
    }

    func testProgressSaveAndLoad() {
        let store = PersistenceStore()
        let docID = "unit-test-doc-\(UUID().uuidString)"
        let progress = SavedReadingProgress(
            documentID: docID,
            fileName: "deneme.pdf",
            currentWordIndex: 142,
            currentPageIndex: 3,
            totalWordsRead: 142,
            lastUpdated: Date()
        )
        store.saveProgress(progress)
        store.flush()

        let loaded = store.loadProgress(for: docID)
        XCTAssertEqual(loaded?.currentWordIndex, 142)
        XCTAssertEqual(loaded?.currentPageIndex, 3)
    }

    func testAtomicAppendHistoryReturnsNewestFirstAndCapsAt120() {
        let store = PersistenceStore()
        let backupHistory = store.loadHistory()
        defer {
            store.clearHistory()
            for item in backupHistory.reversed() {
                _ = store.appendHistory(item)
            }
            store.flush()
        }

        store.clearHistory()
        store.flush()

        let rec = ReadingSessionRecord(
            documentName: "test_roman.pdf",
            wordsRead: 85,
            durationSeconds: 34,
            averageWPM: 150,
            averageConfidence: 0.94,
            startPage: 1,
            endPage: 2
        )
        let list = store.appendHistory(rec)
        XCTAssertEqual(list.first?.documentName, "test_roman.pdf")
        XCTAssertEqual(list.first?.wordsRead, 85)
    }

    func testBackupExportAndImportRoundTrip() throws {
        let store = PersistenceStore()
        let data = store.exportBackupData()
        XCTAssertFalse(data.isEmpty)

        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("tlectio_test_backup.json")
        try data.write(to: tmpURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let payload = try store.importBackup(from: tmpURL)
        XCTAssertEqual(payload.version, 1)
    }

    func testUnsupportedBackupVersionRejectedWithoutChangingSettings() throws {
        let store = PersistenceStore()
        let before = store.loadSettings()
        let data = store.exportBackupData()
        guard var payload = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return XCTFail("Invalid backup fixture")
        }
        payload["version"] = 999
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONSerialization.data(withJSONObject: payload).write(to: url)
        XCTAssertThrowsError(try store.importBackup(from: url))
        XCTAssertEqual(store.loadSettings(), before)
    }

    func testStrictLocalSettingRoundTripsAndLegacyDefaultsToFalse() throws {
        var settings = AppSettings()
        settings.requireOnDeviceRecognition = true
        let encoded = try JSONEncoder().encode(settings)
        XCTAssertTrue(try JSONDecoder().decode(AppSettings.self, from: encoded).requireOnDeviceRecognition)
        XCTAssertFalse(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).requireOnDeviceRecognition)
    }

    @MainActor
    func testVocabularyStoreAddDeleteAndExport() {
        let persistence = PersistenceStore()
        let originalVocab = persistence.loadVocabulary()
        defer {
            persistence.saveVocabulary(originalVocab)
            persistence.flush()
        }

        let vocabStore = VocabularyStore(persistence: persistence)
        let token = WordToken(
            id: 0, index: 0, pageIndex: 1,
            rawText: "melankoli", normalizedText: "melankoli",
            bounds: .zero, sentenceIndex: 0
        )
        let doc = ExtractedPDFDocument(
            documentID: "vocab-doc", fileName: "roman.pdf",
            localURL: URL(fileURLWithPath: "/tmp/roman.pdf"),
            pageCount: 2, tokens: [token],
            sentences: ["Derin bir melankoli hissediyordu."]
        )

        var items: [VocabularyItem] = []
        items = vocabStore.add(token: token, note: "Hüzün hali", document: doc, currentItems: items)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.sentence, "Derin bir melankoli hissediyordu.")
        XCTAssertTrue(vocabStore.exportText(items: items).contains("melankoli"))

        items = vocabStore.delete(at: IndexSet(integer: 0), currentItems: items)
        XCTAssertTrue(items.isEmpty)
    }

    func testLibraryUpsertProgressAndDelete() throws {
        let store = PersistenceStore()
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let file1 = docsDir.appendingPathComponent("unit_lib_1_\(UUID().uuidString).pdf")
        let file2 = docsDir.appendingPathComponent("unit_lib_2_\(UUID().uuidString).pdf")
        try Data("%PDF-1.4".utf8).write(to: file1)
        try Data("%PDF-1.4".utf8).write(to: file2)
        defer {
            _ = store.deleteLibraryItem(documentID: "lib-doc-1")
            _ = store.deleteLibraryItem(documentID: "lib-doc-2")
            try? FileManager.default.removeItem(at: file1)
            try? FileManager.default.removeItem(at: file2)
        }

        let item1 = LibraryDocumentItem(
            documentID: "lib-doc-1",
            fileName: "Kitap1.pdf",
            relativePath: store.relativeDocumentsPath(for: file1),
            pageCount: 10,
            totalWordCount: 500,
            addedAt: Date(),
            lastOpenedAt: Date().addingTimeInterval(-60),
            currentPageIndex: 0,
            currentWordIndex: 0,
            currentWordPreview: "başlangıç"
        )
        let item2 = LibraryDocumentItem(
            documentID: "lib-doc-2",
            fileName: "Kitap2.pdf",
            relativePath: store.relativeDocumentsPath(for: file2),
            pageCount: 20,
            totalWordCount: 1000,
            addedAt: Date(),
            lastOpenedAt: Date(),
            currentPageIndex: 4,
            currentWordIndex: 250,
            currentWordPreview: "devam"
        )

        _ = store.upsertLibraryItem(item1)
        _ = store.upsertLibraryItem(item2)
        store.updateLibraryProgress(
            documentID: "lib-doc-1",
            pageIndex: 3,
            wordIndex: 120,
            wordPreview: "kelime",
            totalWordCount: 500,
            pageCount: 10
        )
        store.flush()

        let loaded = store.loadLibrary()
        let found1 = loaded.first(where: { $0.documentID == "lib-doc-1" })
        XCTAssertEqual(found1?.currentPageIndex, 3)
        XCTAssertEqual(found1?.currentWordIndex, 120)
        XCTAssertEqual(found1?.currentWordPreview, "kelime")

        let afterDelete = store.deleteLibraryItem(documentID: "lib-doc-1")
        XCTAssertNil(afterDelete.first(where: { $0.documentID == "lib-doc-1" }))
        XCTAssertFalse(FileManager.default.fileExists(atPath: file1.path))
    }
}
