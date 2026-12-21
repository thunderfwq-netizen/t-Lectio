import XCTest
@testable import PDFTakip

/// Deepgram EU WebSocket URL kurulumu, hata lokalizasyonu ve gizli tanılama varsayılanlarını doğrular.
final class DeepgramReconnectTests: XCTestCase {

    func testDeepgramEUHostAndListenURLParameters() {
        XCTAssertEqual(DeepgramWebSocketService.euHost, "api.eu.deepgram.com")
        XCTAssertEqual(DeepgramWebSocketService.prewarmURL?.host, "api.eu.deepgram.com")

        let url = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["edebiyat", "Tanpınar"]
        )
        XCTAssertNotNil(url)
        let abs = url?.absoluteString ?? ""
        XCTAssertTrue(abs.hasPrefix("wss://api.eu.deepgram.com/v1/listen?"))
        XCTAssertTrue(abs.contains("model=nova-3"))
        XCTAssertTrue(abs.contains("language=tr"))
        XCTAssertTrue(abs.contains("encoding=linear16"))
        XCTAssertTrue(abs.contains("sample_rate=16000"))
        XCTAssertTrue(abs.contains("interim_results=true"))
        XCTAssertTrue(abs.contains("endpointing=100"))
        XCTAssertTrue(abs.contains("keyterm=edebiyat"))
    }

    func testDeepgramLocalizedErrorMessages() {
        let auth401 = DeepgramWebSocketService.localizedErrorMessage(code: 401, fallback: "err")
        XCTAssertTrue(auth401.contains("anahtar") || auth401.contains("yetkisiz"))

        let quota429 = DeepgramWebSocketService.localizedErrorMessage(code: 429, fallback: "err")
        XCTAssertTrue(quota429.contains("429") || quota429.contains("sınır"))

        let offline = DeepgramWebSocketService.localizedErrorMessage(code: NSURLErrorNotConnectedToInternet, fallback: "err")
        XCTAssertTrue(offline.contains("İnternet"))

        let server503 = DeepgramWebSocketService.localizedErrorMessage(code: 503, fallback: "err")
        XCTAssertTrue(server503.contains("503"))
    }

    func testDeepgramBatchAndPreRollConstants() {
        XCTAssertEqual(DeepgramWebSocketService.batchThresholdBytes, 640)
        XCTAssertEqual(DeepgramWebSocketService.maxPreRollBytes, 48_000)
    }

    func testHiddenDiagnosticsDefaultsOffAndMachMemoryPositive() {
        let settings = AppSettings()
        XCTAssertFalse(settings.showHiddenDiagnosticsHUD)
        let memMB = LiveDiagnosticsMonitor.currentPhysicalMemoryMB()
        XCTAssertGreaterThan(memMB, 0.0)
    }

    // MARK: - Kademe A (0 Risk) Deepgram + Tetikleyici Kelime Testleri

    func testDeepgramNoDelayAndFinalizeConstantsPreserved() {
        let url = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["İlker", "Can", "edebiyat"]
        )
        let abs = url?.absoluteString ?? ""
        XCTAssertTrue(abs.contains("no_delay=true"))
        XCTAssertTrue(abs.contains("endpointing=100"))
        XCTAssertEqual(DeepgramWebSocketService.silenceFinalizeDelaySeconds, 0.22, accuracy: 0.001)
        XCTAssertEqual(DeepgramWebSocketService.minFinalizeIntervalSeconds, 0.80, accuracy: 0.001)
    }

    func testDeepgramDecodeTranscriptEventHandlesSpeechFinalAndEmptyFinalize() {
        let speechFinalJSON = """
        {"type":"Results","is_final":false,"speech_final":true,"from_finalize":false,"channel":{"alternatives":[{"transcript":"Can sıradaki"}]}}
        """
        let event1 = DeepgramWebSocketService.decodeTranscriptEvent(from: speechFinalJSON)
        XCTAssertNotNil(event1)
        XCTAssertEqual(event1?.transcript, "Can sıradaki")
        XCTAssertTrue(event1?.isFinal == true)
        XCTAssertTrue(event1?.isBoundary == true)

        let emptyFinalizeJSON = """
        {"type":"Results","is_final":true,"speech_final":false,"from_finalize":true,"channel":{"alternatives":[{"transcript":""}]}}
        """
        let event2 = DeepgramWebSocketService.decodeTranscriptEvent(from: emptyFinalizeJSON)
        XCTAssertNotNil(event2)
        XCTAssertEqual(event2?.transcript, "")
        XCTAssertTrue(event2?.isFinal == true)
        XCTAssertTrue(event2?.isBoundary == true)
    }

    @MainActor
    func testTurkishTitleCaseAndDamerauSimilarity() {
        let trLocale = Locale(identifier: "tr_TR")
        XCTAssertEqual(ReaderViewModel.turkishTitleCase("ilker", locale: trLocale), "İlker")
        XCTAssertEqual(ReaderViewModel.turkishTitleCase("ışıl", locale: trLocale), "Işıl")
        XCTAssertEqual(ReaderViewModel.turkishTitleCase("can", locale: trLocale), "Can")

        // 5 harfli tek transpozisyon: "amhet" <-> "ahmet" = 1 Damerau düzenleme → 1 - 1/5 = 0.80
        XCTAssertEqual(ReaderViewModel.damerauSimilarity("amhet", "ahmet"), 0.80, accuracy: 0.001)
        // 6 harfli tek silme: "mehme" <-> "mehmet" = 1 düzenleme → 1 - 1/6 ≈ 0.833
        XCTAssertGreaterThanOrEqual(ReaderViewModel.damerauSimilarity("mehme", "mehmet"), 0.83)
    }

    @MainActor
    func testShortVocativeAndOffTextNearMissDetection() {
        // 3 harfli isim: belirgin hitap eki (-cım) bağlamsız eşleşir; "cam" reddedilir
        XCTAssertEqual(
            ReaderViewModel.findTriggeredKeyword(
                in: "cancım başla",
                keywords: ["Can"],
                localeIdentifier: "tr_TR"
            ),
            "Can"
        )
        XCTAssertNil(
            ReaderViewModel.findTriggeredKeyword(
                in: "cam açık kalmış",
                keywords: ["Can"],
                localeIdentifier: "tr_TR"
            )
        )

        // Metin dışı yakın kaçırma (near-miss) → AI'ya yükseltme adayı
        XCTAssertTrue(
            ReaderViewModel.hasOffTextNearMissCandidate(
                in: "kan sıradaki",
                keywords: ["can"],
                localeIdentifier: "tr_TR"
            )
        )
        XCTAssertTrue(
            ReaderViewModel.hasOffTextNearMissCandidate(
                in: "amete oku",
                keywords: ["ahmet"],
                localeIdentifier: "tr_TR"
            )
        )
        XCTAssertFalse(
            ReaderViewModel.hasOffTextNearMissCandidate(
                in: "bugün hava çok güzel",
                keywords: ["can", "ahmet", "mehmet"],
                localeIdentifier: "tr_TR"
            )
        )
    }
}
