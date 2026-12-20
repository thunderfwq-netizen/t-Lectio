import XCTest
import CoreGraphics
@testable import PDFTakip

final class TextNormalizerTests: XCTestCase {

    func testTurkishLowercaseAndPunctuationStripping() {
        XCTAssertEqual(TextNormalizer.normalizeWord("İSTANBUL'DA!", localeIdentifier: "tr_TR"), "istanbulda")
        XCTAssertEqual(TextNormalizer.normalizeWord("IŞIK—ÇİÇEK.", localeIdentifier: "tr_TR"), "ışıkçiçek")
        XCTAssertEqual(TextNormalizer.normalizeWord("1923’te", localeIdentifier: "tr_TR"), "1923te")
    }

    func testTokenizeTranscriptHandlesWhitespaceAndPunctuation() {
        let tokens = TextNormalizer.tokenizeTranscript("  Bir, iki;   üç.\nDört! ", localeIdentifier: "tr_TR")
        XCTAssertEqual(tokens, ["bir", "iki", "üç", "dört"])
    }

    func testTokenizeTranscriptSplitsEmDashAndSlashWithoutSpaces() {
        let tokens = TextNormalizer.tokenizeTranscript("İSTANBUL'da, kitap—şöyle (deneme/örnek) • 123", localeIdentifier: "tr_TR")
        XCTAssertEqual(tokens, ["istanbulda", "kitap", "şöyle", "deneme", "örnek", "123"])
    }

    func testTurkishStemAndInflectionSimilarity() {
        XCTAssertEqual(TextNormalizer.turkishStem("kitaplarından"), "kitap")
        XCTAssertEqual(TextNormalizer.turkishStem("kitapları"), "kitap")
        XCTAssertEqual(TextNormalizer.turkishStem("evlerimizdeki"), "evlerimiz")
        XCTAssertGreaterThanOrEqual(TextNormalizer.similarity("kitaplarından", "kitapları"), 0.85)
    }

    func testPhoneticSkeletonAndSimilarity() {
        XCTAssertEqual(TextNormalizer.phoneticSkeleton("karakter"), TextNormalizer.phoneticSkeleton("garakder"))
        XCTAssertGreaterThanOrEqual(TextNormalizer.phoneticSimilarity("toplumsal", "doblumsal"), 0.85)
        XCTAssertEqual(TextNormalizer.phoneticSimilarity("ve", "de"), 0.0, "3 harften kısa kelimeler fonetik eşleşmemeli")
    }

    func testSimilarityEdgeCases() {
        XCTAssertEqual(TextNormalizer.similarity("roman", "roman"), 1.0)
        XCTAssertEqual(TextNormalizer.similarity("", "roman"), 0.0)
        XCTAssertLessThan(TextNormalizer.similarity("elma", "gökyüzü"), 0.3)
    }

    func testExtractKeytermsPrioritizesProperNounsAndLongWords() {
        let words = ["Sabah", "erkenden", "Kürk", "Mantolu", "Madonna", "okuyan", "Raif", "Efendi", "yürüdü.", "Raif", "Efendi", "düşündü."]
        let tokens = words.enumerated().map { i, raw in
            WordToken(id: i, index: i, pageIndex: 0, rawText: raw, normalizedText: TextNormalizer.normalizeWord(raw), bounds: .zero, sentenceIndex: -1)
        }
        let keyterms = TextNormalizer.extractKeyterms(from: tokens, limit: 10)
        XCTAssertTrue(keyterms.contains("Raif"), "Tekrarlanan özel isim keyterms içinde yer almalı")
        XCTAssertTrue(keyterms.contains("Efendi"))
    }
}
