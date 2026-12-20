import XCTest
@testable import PDFTakip

@MainActor
final class ReaderViewModelTests: XCTestCase {

    func testInitialDefaultsAndEmptyDocumentSafety() {
        let vm = ReaderViewModel()
        XCTAssertFalse(vm.isListening)
        XCTAssertFalse(vm.isSimulating)
        XCTAssertEqual(vm.progressPercentage >= 0.0 && vm.progressPercentage <= 1.0, true)

        // Belge yokken startListening hata uyarısı göstermeli
        let hadDoc = (vm.extractedDoc != nil)
        if !hadDoc {
            vm.startListening()
            XCTAssertTrue(vm.showAlert)
        }
    }

    func testUpdateSettingsPersistsLookaheadAndTheme() {
        let vm = ReaderViewModel()
        let original = vm.settings
        defer { vm.updateSettings(original) }

        var updated = original
        updated.lookaheadWindowSize = 12
        updated.theme = .dark
        vm.updateSettings(updated)

        XCTAssertEqual(vm.settings.lookaheadWindowSize, 12)
        XCTAssertEqual(vm.settings.theme, .dark)
    }

    func testLearningReportCacheConsistency() {
        let vm = ReaderViewModel()
        let first = vm.learningReport
        let second = vm.learningReport
        XCTAssertEqual(first.estimatedComprehensionPercent, second.estimatedComprehensionPercent)
        XCTAssertEqual(first.totalTrackedMinutes, second.totalTrackedMinutes)
    }

    func testExportBackupDocumentProducesValidJSONPayload() throws {
        let vm = ReaderViewModel()
        let doc = vm.exportBackupDocument()
        XCTAssertFalse(doc.data.isEmpty)
        let decoded = try JSONDecoder().decode(AppBackupPayload.self, from: doc.data)
        XCTAssertEqual(decoded.version, 1)
    }
}
