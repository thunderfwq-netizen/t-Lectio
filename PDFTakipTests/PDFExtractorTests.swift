import XCTest
import UIKit
@testable import PDFTakip

/// PDFExtractor sihirli başlık doğrulaması, önbellek stratejisi ve gerçek PDFKit metin çıkarma testleri.
final class PDFExtractorTests: XCTestCase {

    func testShouldCacheExtractedDocumentRules() {
        XCTAssertTrue(PDFExtractor.shouldCacheExtractedDocument(usedOCR: true, pageCount: 1, tokenCount: 50))
        XCTAssertTrue(PDFExtractor.shouldCacheExtractedDocument(usedOCR: false, pageCount: 40, tokenCount: 6000))
        XCTAssertFalse(PDFExtractor.shouldCacheExtractedDocument(usedOCR: false, pageCount: 2, tokenCount: 120))
    }

    func testOCRCacheFileNameIncludesDocumentIDAndLocale() {
        let name = PDFExtractor.ocrCacheFileName(documentID: "doc-123", localeIdentifier: "tr_TR")
        XCTAssertTrue(name.contains("doc-123"))
        XCTAssertTrue(name.contains("tr_TR"))
    }

    func testExtractFromLocalURLRejectsCorruptNonPDFHeader() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("corrupt-\(UUID().uuidString).pdf")
        try Data("NOT_A_PDF_HEADER".utf8).write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let extractor = PDFExtractor()
        XCTAssertThrowsError(
            try extractor.extractFromLocalURL(
                tempURL,
                documentID: "corrupt-doc",
                fileName: "corrupt.pdf",
                localeIdentifier: "tr_TR"
            )
        )
    }

    func testExtractFromLocalURLExtractsTokensFromGeneratedPDF() throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("sample-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        let pdfData = renderer.pdfData { ctx in
            ctx.beginPage()
            let sample = "Türkiye Cumhuriyeti anayasası ve çağdaş hukuk sistemi metin takibi testi."
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18)
            ]
            sample.draw(in: CGRect(x: 40, y: 60, width: 520, height: 200), withAttributes: attrs)
        }
        try pdfData.write(to: tempURL)

        let extractor = PDFExtractor()
        let extracted = try extractor.extractFromLocalURL(
            tempURL,
            documentID: "sample-doc",
            fileName: "sample.pdf",
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(extracted.pageCount, 1)
        XCTAssertGreaterThanOrEqual(extracted.tokens.count, 8)
    }
}
