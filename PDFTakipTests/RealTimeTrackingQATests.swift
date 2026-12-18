import XCTest
@testable import PDFTakip

/// Gerçek zamanlı takip motoru (eski kararlı çekirdek) ve Deepgram JSON ayrıştırma doğrulama testleri.
final class RealTimeTrackingQATests: XCTestCase {

    private func makeTokens(_ words: [String], pageIndex: Int = 0) -> [WordToken] {
        words.enumerated().map { idx, w in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: pageIndex,
                rawText: w,
                normalizedText: TextNormalizer.normalizeWord(w, localeIdentifier: "tr_TR"),
                bounds: .zero,
                sentenceIndex: 0
            )
        }
    }

    func test01_SingleLetterSTTErrorDoesNotStallCursor() {
        let tokens = makeTokens(["bilgisayar", "mühendisliği", "temel", "ilkeleri"])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        let u1 = engine.processTranscript("bilgisiyar", isFinal: true, source: .deepgram)
        XCTAssertEqual(u1?.newWordIndex, 0)
        let u2 = engine.processTranscript("muhendisligi", isFinal: true, source: .deepgram)
        XCTAssertEqual(u2?.newWordIndex, 1)
    }

    func test02_NearStrongBigramAdvancesCleanly() {
        let tokens = makeTokens(["kitap", "okuma", "kitap", "sevgisi", "artar"])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        _ = engine.processTranscript("kitap okuma", isFinal: true, source: .deepgram)
        let u = engine.processTranscript("kitap sevgisi", isFinal: true, source: .deepgram)
        XCTAssertEqual(u?.newWordIndex, 3)
    }

    func test03_DeepgramConfigureSuccessAndFailureStateMachine() {
        let service = DeepgramWebSocketService()
        service.parseDeepgramJSON(#"{"type":"ConfigureSuccess"}"#)
        XCTAssertFalse(service.isConfigurePending)

        service.parseDeepgramJSON(#"{"type":"ConfigureFailure"}"#)
        XCTAssertFalse(service.isConfigurePending)
        XCTAssertTrue(service.activeConfiguredKeyterms.isEmpty)
    }

    func test04_PDFReplacementResetsMatcherAndNeverUsesOldTokens() {
        let docA = makeTokens(["alfa", "beta", "gama", "delta"])
        let docB = makeTokens(["kirmizi", "mavi", "yesil", "sari"])
        let engine = WordMatcherEngine()

        engine.configure(tokens: docA, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        XCTAssertEqual(engine.processTranscript("alfa beta", isFinal: true, source: .deepgram)?.newWordIndex, 1)

        engine.configure(tokens: docB, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        XCTAssertNil(engine.processTranscript("gama delta", isFinal: true, source: .deepgram))
        XCTAssertEqual(engine.processTranscript("kirmizi mavi", isFinal: true, source: .deepgram)?.newWordIndex, 1)
    }

    func test05_LongDocumentStressLatencyAndDeterministicReplay() {
        var words: [String] = []
        for i in 0..<250 {
            words.append("sozcuk\(i)")
        }
        let tokens = makeTokens(words)
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        let t0 = Date()
        var matched = 0
        for i in 0..<tokens.count {
            let ts = t0.addingTimeInterval(Double(i) * 0.35)
            if let u = engine.processTranscript(tokens[i].rawText, isFinal: (i % 3 == 0), source: .deepgram, now: ts) {
                XCTAssertEqual(u.newWordIndex, i)
                matched += 1
            }
        }
        XCTAssertEqual(matched, tokens.count)
        XCTAssertLessThan(engine.averageMatchLatencyMs, 25.0)
    }

    func test06_DeepgramSpeechFinalFlagParsedAsFinal() {
        let service = DeepgramWebSocketService()
        var received: [(String, Bool)] = []
        var speechFinals = 0
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, isFinal in received.append((t, isFinal)) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()
        service.onSpeechFinal = { speechFinals += 1 }

        service.parseDeepgramJSON(#"{"is_final":false,"speech_final":true,"channel":{"alternatives":[{"transcript":"merhaba"}]}}"#)
        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received[0].0, "merhaba")
        XCTAssertEqual(speechFinals, 1)
        XCTAssertTrue(service.lastSpeechFinal)
    }
}
