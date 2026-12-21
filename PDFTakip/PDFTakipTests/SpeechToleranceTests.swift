import XCTest
@testable import PDFTakip

final class SpeechToleranceTests: XCTestCase {

    func testRhotacismPairsMatchCleanly() {
        let sim1 = SpeechArticulationEngine.similarity(spoken: "ayaba", target: "araba", profile: .articulatory)
        XCTAssertGreaterThanOrEqual(sim1, 0.78)
        let sim2 = SpeechArticulationEngine.similarity(spoken: "biyak", target: "bırak", profile: .articulatory)
        XCTAssertGreaterThanOrEqual(sim2, 0.72)
    }

    func testSigmatismPairsMatchCleanly() {
        let sim = SpeechArticulationEngine.similarity(spoken: "tabah", target: "sabah", profile: .articulatory)
        XCTAssertGreaterThanOrEqual(sim, 0.76)
    }

    func testElisionAndColloquialContractionsMatchCleanly() {
        let sim = SpeechArticulationEngine.similarity(spoken: "geliyom", target: "geliyorum", profile: .articulatory)
        XCTAssertGreaterThanOrEqual(sim, 0.75)
    }

    func testUnrelatedAndShortWordsDoNotFalseMatch() {
        let sim = SpeechArticulationEngine.similarity(spoken: "masa", target: "kedi", profile: .articulatory)
        XCTAssertLessThan(sim, 0.50)
    }

    func testWordMatcherTracksPeltekReaderAndLearnsProfile() {
        let words = ["sabah", "erken", "araba", "ile", "okula", "gidiyorum"]
        let tokens = words.enumerated().map { idx, w in
            WordToken(id: idx, index: idx, pageIndex: 0, rawText: w, normalizedText: TextNormalizer.normalizeWord(w), bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 8, speechTolerance: .articulatory, localeIdentifier: "tr_TR")

        XCTAssertEqual(engine.processTranscript("tabah")?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("tabah eyken")?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("eyken ayaba")?.newWordIndex, 2)
    }

    func testAppSettingsDecodesLegacyJSONWithDefaultArticulatoryTolerance() throws {
        let json = #"{}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertEqual(decoded.speechTolerance, .articulatory)
    }
}
