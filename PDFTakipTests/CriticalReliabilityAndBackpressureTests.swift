import XCTest
@testable import PDFTakip

/// Aktif okuma sırasında PDF değişimi, ses kesintisi sonrası güvenli imleç davranışı ve
/// Deepgram / SpeechPipelineCoordinator temel sözleşmelerini doğrular.
final class CriticalReliabilityAndBackpressureTests: XCTestCase {

    func testPDFReplacementDuringActiveRecognitionResetsState() {
        let tokensA = ["birinci", "kitap", "metni"].enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let tokensB = ["farkli", "belge", "icerigi"].enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokensA, localeIdentifier: "tr_TR")
        XCTAssertEqual(engine.processTranscript("birinci kitap", isFinal: true, source: .deepgram)?.newWordIndex, 1)

        engine.configure(tokens: tokensB, localeIdentifier: "tr_TR")
        XCTAssertNil(engine.processTranscript("metni", isFinal: true, source: .deepgram))
        XCTAssertEqual(engine.processTranscript("farkli belge", isFinal: true, source: .deepgram)?.newWordIndex, 1)
    }

    func testAudioLossNeverCausesUnsafeCursorJump() {
        let words = ["giris", "cumlesi"] + (0..<12).map { "ara\($0)" } + ["uzakkelime", "devam"]
        let tokens = words.enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        _ = engine.processTranscript("giris cumlesi", isFinal: true, source: .deepgram)

        engine.notifyAudioDiscontinuity()
        XCTAssertEqual(engine.trackingState, .recoveringFromStall)

        let jump = engine.processTranscript("uzakkelime", isFinal: true, source: .deepgram)
        XCTAssertNil(jump, "Ses kaybı sonrası bağlamsız uzak tek kelimeyle imleç sıçramamalı")
    }

    @MainActor
    func testSpeechPipelineCoordinatorStopAndHintsAreSafe() {
        let coordinator = SpeechPipelineCoordinator()
        coordinator.updateContextualHints(["kitap", "sayfa", "okuma"])
        coordinator.stop(keepSessionForPiP: false)
        XCTAssertFalse(coordinator.isListening)
    }

    func testDeepgramListenURLContainsCoreStreamingParameters() {
        let euURL = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["cumhuriyet", "edebiyat"]
        )
        XCTAssertEqual(euURL?.host, DeepgramWebSocketService.euHost)
        XCTAssertEqual(DeepgramWebSocketService.batchThresholdBytes, 1_280)
        XCTAssertTrue(euURL?.absoluteString.contains("endpointing=100") == true)
        XCTAssertTrue(euURL?.absoluteString.contains("interim_results=true") == true)
    }
}
