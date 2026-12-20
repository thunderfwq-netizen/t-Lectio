import XCTest
import CoreGraphics
@testable import PDFTakip

/// Geçici (partial) transkript koruma mekanizması, yeni bulut STT meta verileri ve
/// CloudSTTUsageStore maliyet/kota hesaplamalarını doğrulayan birim testleri.
final class PartialGuardAndCloudSTTTests: XCTestCase {

    private func makeTokens(_ text: String) -> [WordToken] {
        text.split(separator: " ").enumerated().map { idx, word in
            let raw = String(word)
            return WordToken(
                id: idx,
                index: idx,
                pageIndex: 0,
                rawText: raw,
                normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR"),
                bounds: CGRect(x: CGFloat(idx * 40), y: 100, width: 35, height: 18),
                sentenceIndex: 0
            )
        }
    }

    func testPartialTranscriptDoesNotTriggerPrematureFarJumpOrOffText() {
        let engine = WordMatcherEngine()
        let tokens = makeTokens("birinci kelime ikinci kelime ucuncu kelime dorduncu kelime besinci kelime altinci kelime")
        engine.configure(
            tokens: tokens,
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            localeIdentifier: "tr_TR"
        )

        // 1. Adım: Yakın normal ilerleme (partial bile olsa 1 adım anında ilerler)
        let first = engine.processTranscript("birinci", isFinal: false)
        XCTAssertEqual(first?.newWordIndex, 0)

        // 2. Adım: Geçici (partial) transkriptte alakasız/uzak konuşma wideResync veya offText tetiklememeli
        let t0 = Date()
        let later = t0.addingTimeInterval(12.0)
        let noisyPartial = engine.processTranscript("tamamen alakasiz baska bir cumle", isFinal: false, now: later)
        XCTAssertNil(noisyPartial)
        XCTAssertEqual(engine.trackingState, .tracking, "Geçici (partial) transkript erken offTextSpeech tetiklememeli")

        // 3. Adım: Kesinleşmiş (final) transkriptle beklenen davranış korunmalı
        _ = engine.processTranscript("tamamen alakasiz baska bir cumle daha", isFinal: true, now: later.addingTimeInterval(6.0))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)
    }

    func testSTTEngineMetadataCompletenessForAllCloudProviders() {
        let cloudEngines = STTEngineMode.allCases.filter(\.isCloudProvider)
        XCTAssertEqual(cloudEngines.count, 7, "Deepgram + 6 ek bulut STT sağlayıcısı tanımlı olmalı")

        for engine in cloudEngines {
            XCTAssertFalse(engine.shortDisplayName.isEmpty, "\(engine.rawValue) shortDisplayName boş olmamalı")
            XCTAssertFalse(engine.freeTierBadge.isEmpty, "\(engine.rawValue) freeTierBadge boş olmamalı")
            XCTAssertNotNil(engine.apiKeyConsoleURL, "\(engine.rawValue) için resmi API konsol URL'i tanımlı olmalı")
            XCTAssertEqual(engine.apiKeyConsoleURL?.scheme, "https", "\(engine.rawValue) konsol bağlantısı HTTPS olmalı")
            XCTAssertNotNil(engine.billingDashboardURL, "\(engine.rawValue) için fatura/kredi bağlantısı tanımlı olmalı")
        }
    }

    func testCloudSTTUsageStoreRecordsMinutesAndDetectsLimit() {
        let suiteName = "com.tlectio.tests.cloudUsage.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Test UserDefaults suite oluşturulamadı")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CloudSTTUsageStore(defaults: defaults)
        store.setSpendingLimitUSD(1.0, for: .deepgramCloud)
        store.recordListeningSeconds(600, for: .deepgramCloud) // 10 dakika

        XCTAssertEqual(store.usedMinutes(for: .deepgramCloud), 10.0, accuracy: 0.01)
        XCTAssertGreaterThan(store.estimatedSpendUSD(for: .deepgramCloud), 0.0)
        XCTAssertEqual(store.snapshot(for: .deepgramCloud).spendingLimitUSD, 1.0, accuracy: 0.001)
        XCTAssertFalse(store.isOverLimit(for: .deepgramCloud))
    }

    func testDeepgramURLDoesNotEmbedAPIKeyInQueryString() {
        let url = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["anayasa"]
        )
        XCTAssertNotNil(url)
        let absolute = url?.absoluteString ?? ""
        XCTAssertFalse(absolute.contains("key="), "API anahtarı URL sorgu parametresinde taşınmamalı")
        XCTAssertFalse(absolute.contains("token="), "Token URL sorgu parametresinde taşınmamalı")
    }
}
