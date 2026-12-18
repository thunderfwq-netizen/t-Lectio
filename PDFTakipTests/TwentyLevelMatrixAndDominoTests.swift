import XCTest
@testable import PDFTakip

final class TwentyLevelMatrixAndDominoTests: XCTestCase {

    private func makeTokens(_ words: [String]) -> [WordToken] {
        words.enumerated().map { idx, w in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: 0,
                rawText: w,
                normalizedText: TextNormalizer.normalizeWord(w, localeIdentifier: "tr_TR"),
                bounds: .zero,
                sentenceIndex: 0
            )
        }
    }

    func testSequentialAndPrefixAndStallRecoveryMatrix() {
        let words = ["cumhuriyet", "döneminde", "eğitim", "reformları", "hızla", "gerçekleştirildi"]
        let tokens = makeTokens(words)
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, speechTolerance: .articulatory, localeIdentifier: "tr_TR")

        let t0 = Date()
        XCTAssertEqual(engine.processTranscript("cumhuryet", isFinal: true, source: .deepgram, now: t0)?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("dönemnde", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.4))?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("eğitim reformları", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.9))?.newWordIndex, 3)
        XCTAssertEqual(engine.processTranscript("hızla", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(1.3))?.newWordIndex, 4)
        XCTAssertEqual(engine.processTranscript("gerç", isFinal: false, source: .deepgram, now: t0.addingTimeInterval(1.6))?.newWordIndex, 5)
    }

    func testDeepgramListenURLIncludesNova3Keyterms() {
        let url = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["edebiyat", "Tanpınar"]
        )
        XCTAssertNotNil(url)
        XCTAssertTrue(url?.absoluteString.contains("keyterm=edebiyat") == true)
    }
}
