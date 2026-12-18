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
        XCTAssertEqual(DeepgramWebSocketService.batchThresholdBytes, 1_280)
        XCTAssertEqual(DeepgramWebSocketService.maxPreRollBytes, 48_000)
    }

    func testHiddenDiagnosticsDefaultsOffAndMachMemoryPositive() {
        let settings = AppSettings()
        XCTAssertFalse(settings.showHiddenDiagnosticsHUD)
        let memMB = LiveDiagnosticsMonitor.currentMemoryFootprintMB()
        XCTAssertGreaterThan(memMB, 0.0)
    }
}
