import XCTest
@testable import PDFTakip

/// 20 seviyeli fonksiyonel + stres testi ve 25 kritik regresyon senaryosunu deterministik
/// (sıfır ağ çağrılı, enjekte edilebilir zaman damgalı) biçimde doğrulayan kalite güvence paketi.
final class RealTimeTrackingQATests: XCTestCase {

    // MARK: - Yardımcı Fabrika

    private func makeMultiPageTokens(pages: [[String]]) -> [WordToken] {
        var tokens: [WordToken] = []
        var idx = 0
        for (pageIndex, words) in pages.enumerated() {
            for raw in words {
                let norm = TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR")
                tokens.append(
                    WordToken(
                        id: idx,
                        index: idx,
                        pageIndex: pageIndex,
                        rawText: raw,
                        normalizedText: norm,
                        bounds: CGRect(x: 10, y: CGFloat(10 + idx * 12), width: 40, height: 12),
                        sentenceIndex: pageIndex
                    )
                )
                idx += 1
            }
        }
        return tokens
    }

    // MARK: - Test 1..11: Eşleştirme, Sıçrama ve Sayfa Sınırı Koruması

    func test01_SingleLetterSTTErrorDoesNotStallCursor() {
        let tokens = makeMultiPageTokens(pages: [["bilgisayar", "muhendisligi", "dersinde", "algoritma", "ogreniyoruz"]])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        let u1 = engine.processTranscript("bilgisiyar", isFinal: true, source: .deepgram)
        XCTAssertEqual(u1?.newWordIndex, 0)
        let u2 = engine.processTranscript("muhendisligi", isFinal: true, source: .deepgram)
        XCTAssertEqual(u2?.newWordIndex, 1)
    }

    func test02_NearStrongBigramNotBrokenBySingleWordDisambiguation() {
        let tokens = makeMultiPageTokens(pages: [["kitap", "okuma", "aliskanligi", "kitap", "sevgisi", "kazandirir"]])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        _ = engine.processTranscript("kitap okuma", source: .deepgram)
        let u = engine.processTranscript("kitap sevgisi", source: .deepgram)
        XCTAssertEqual(u?.newWordIndex, 4, "Yakın +1..+4 bigram erken tek-kelime eşleşmesiyle bozulmamalı")
    }

    func test03_ContextlessSingleWordNeverLeapsFifteenAheadOnStall() {
        let filler = (0..<14).map { "metin\($0)" }
        let words = ["baslangic"] + filler + ["hedefkelime", "sonraki"]
        let tokens = makeMultiPageTokens(pages: [words])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 8, localeIdentifier: "tr_TR")

        let t0 = Date()
        _ = engine.processTranscript("baslangic", now: t0)
        // 5 saniye sonra farklı cümle bağlamıyla yalnızca sonda tekrar eden tek kelime
        let u = engine.processTranscript("alakasiz baska bir soz hedefkelime", now: t0.addingTimeInterval(5.0))
        // 15 kelime ilerideki tek kelimeye bağlamsız sıçrama olmamalı (aynı sayfada benzersiz +25 yalnızca offText dışında ve tek başına)
        if let u {
            XCTAssertLessThan(u.newWordIndex, 16)
        }
    }

    func test04_05_06_07_BackwardJumpRequiresStrongTrigramWithin35WordsAndRespectsEchoWindow() {
        let words = [
            "birinci", "ozgun", "cumle", "burada", "basliyor",
            "daha", "sonra", "bircok", "farkli", "konular",
            "detayli", "sekilde", "anlatilir", "ogrenciler", "dinler",
            "notlar", "alinir", "ornekler", "cozulur", "tartisma",
            "devam", "eder", "yeni", "bolum", "acilir",
            "kavramlar", "pekistirilir", "sorular", "yanitlanir", "ozet",
            "yapilir", "ders", "sonuna", "yaklasilir", "tekrar",
            "planlanir", "gelecek", "hafta", "konusu", "belirlenir",
            "kapanis", "mesaji", "verilir"
        ]
        let tokens = makeMultiPageTokens(pages: [words])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        let t0 = Date()
        for i in 0..<40 {
            _ = engine.processTranscript(words[i], now: t0.addingTimeInterval(Double(i) * 0.25))
        }

        // TEST 4: 2 kelimelik bigram ile geri sıçrama yasak
        let biBack = engine.processTranscript("detayli sekilde", now: t0.addingTimeInterval(15.0))
        XCTAssertNil(biBack, "Bigram ile geri sıçrama yasak")

        // TEST 6: -35 sınırı dışındaki (index 0..2) trigram ile geri sıçrama yasak
        let farBack = engine.processTranscript("birinci ozgun cumle", now: t0.addingTimeInterval(16.0))
        XCTAssertNil(farBack, "-35 kelime sınırının ötesine geri sıçrama yapılmamalı")

        // TEST 7: Son 16 kelime yankı penceresindeki (index 30..32) trigram yankısı geri sıçratmamalı
        let echoBack = engine.processTranscript("yapilir ders sonuna", now: t0.addingTimeInterval(17.0))
        XCTAssertNil(echoBack, "Son 16 kelime yankı penceresine geri sıçranmamalı")
    }

    func test08_09_10_11_PageBoundaryRulesEnforcedStrictly() {
        let p0 = (0..<35).map { "sayfabir\($0)" }
        let p1 = ["ikincisayfa", "baslangic", "cumlesi"] + (3..<35).map { "sayfaiki\($0)" }
        let p2 = ["ucuncusayfa", "ozel", "trigrami"] + (3..<20).map { "sayfauc\($0)" }
        let tokens = makeMultiPageTokens(pages: [p0, p1, p2])

        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        let t0 = Date()

        _ = engine.processTranscript("sayfabir0", now: t0)

        // TEST 9: Sayfa 0 ortasındayken Sayfa 1'e 2 kelimeyle geçilemez
        XCTAssertNil(engine.processTranscript("ikincisayfa baslangic", now: t0.addingTimeInterval(5.0)))

        // TEST 10: Sayfa 0'dan Sayfa 2'ye 3 kelimeyle bile otomatik sıçranamaz (abs(pageDelta) >= 2)
        XCTAssertNil(engine.processTranscript("ucuncusayfa ozel trigrami", now: t0.addingTimeInterval(6.0)))

        // TEST 8: Sayfa 0 sonuna gelince Sayfa 1'e doğal geçiş gecikmesiz olmalı
        engine.jump(to: 34)
        XCTAssertEqual(engine.processTranscript("sayfabir34", now: t0.addingTimeInterval(7.0))?.newWordIndex, 34)
        XCTAssertEqual(engine.processTranscript("sayfabir34 ikincisayfa", now: t0.addingTimeInterval(7.3))?.newWordIndex, 35)

        // TEST 11: Sayfa 1 ortasından (index 50) Sayfa 0'a geri dönüş engellenmeli
        engine.jump(to: 50)
        XCTAssertNil(engine.processTranscript("sayfabir32 sayfabir33 sayfabir34", now: t0.addingTimeInterval(13.0)))
    }

    // MARK: - Test 12..17: PDF Dışı Konuşma Histerezisi ve Tekil Olay Sayımı

    func test12_13_14_15_16_17_OffTextHysteresisAndDistinctEventCounting() {
        let words = ["tarihsel", "gelisim", "surecinde", "bilimsel", "yontemler", "onemli", "katkilar", "saglamistir"]
        let tokens = makeMultiPageTokens(pages: [words])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        let t0 = Date()

        XCTAssertEqual(engine.processTranscript("tarihsel gelisim", now: t0)?.newWordIndex, 1)

        // TEST 12 & 13: 3+ sn sessizlik sonrası dolgu sesi off-text tetiklememeli
        _ = engine.processTranscript("eee ııı", now: t0.addingTimeInterval(4.5))
        XCTAssertEqual(engine.trackingState, .tracking)

        // Aynı kelimenin 3 kısmi STT revizyonu 3 ayrı olay sayılmamalı!
        _ = engine.processTranscript("arkadaslar taht", isFinal: false, now: t0.addingTimeInterval(5.0))
        _ = engine.processTranscript("arkadaslar tahta", isFinal: false, now: t0.addingTimeInterval(6.0))
        _ = engine.processTranscript("arkadaslar tahtaya", isFinal: true, now: t0.addingTimeInterval(7.6))
        XCTAssertEqual(engine.trackingState, .tracking, "Aynı kelimenin kısmi revizyonları 3 ayrı PDF dışı olay sayılmamalı")

        // TEST 14: 2 ayrı anlamlı olay hâlâ yeterli değil
        _ = engine.processTranscript("defterleri acalim", isFinal: true, now: t0.addingTimeInterval(8.2))
        XCTAssertEqual(engine.trackingState, .tracking)

        // 3. ayrı anlamlı olayla birlikte zaman şartları da sağlandığında offTextSpeech'e geçmeli
        _ = engine.processTranscript("sinav tarihini yazin", isFinal: true, now: t0.addingTimeInterval(9.0))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        // TEST 16: Off-text durumunda zayıf ön-ekle çıkış yasak
        XCTAssertNil(engine.processTranscript("surec", isFinal: false, now: t0.addingTimeInterval(9.4)))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        // TEST 17: Güvenilir yakın bağlam (bigram) ile anında dönüş
        let resumed = engine.processTranscript("surecinde bilimsel", isFinal: true, now: t0.addingTimeInterval(9.8))
        XCTAssertEqual(resumed?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - Test 18..20: Sağlayıcı-Duyarlı STT Revizyon & Deepgram Configure State Machine

    func test18_19_ProviderAwareRevisionHandlingForDeepgramAndAppleSpeech() {
        let words = ["sabah", "erken", "saatte", "yola", "ciktik", "sabah", "serindi"]
        let tokens = makeMultiPageTokens(pages: [words])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        let t0 = Date()

        // TEST 18: Deepgram tek kelimelik interim sonuçları revizyon filtresinde kaybolmamalı
        let dg1 = engine.processTranscript("sabah", isFinal: false, source: .deepgram, now: t0)
        XCTAssertEqual(dg1?.newWordIndex, 0)
        // Aynı segmentin birebir final kopyası ikinci kez sıçratmamalı
        let dg1Final = engine.processTranscript("sabah", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.2))
        XCTAssertNil(dg1Final, "Aynı Deepgram segmentinin final tekrarı çift ilerleme yapmamalı")
        let dg2 = engine.processTranscript("erken", isFinal: false, source: .deepgram, now: t0.addingTimeInterval(0.4))
        XCTAssertEqual(dg2?.newWordIndex, 1)

        // TEST 19: Apple Speech kümülatif partial revizyonu imleci iki kez ilerletmemeli
        let engineApple = WordMatcherEngine()
        engineApple.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        let a1 = engineApple.processTranscript("saba erken", isFinal: false, source: .appleSpeech, now: t0)
        XCTAssertEqual(a1?.newWordIndex, 1)
        let aRev = engineApple.processTranscript("sabah erken", isFinal: false, source: .appleSpeech, now: t0.addingTimeInterval(0.3))
        XCTAssertNil(aRev)
    }

    func test20_DeepgramConfigureSuccessAndFailureStateMachine() {
        let service = DeepgramWebSocketService()
        service.parseDeepgramJSON(#"{"type":"ConfigureSuccess"}"#)
        XCTAssertFalse(service.isConfigurePending)

        service.parseDeepgramJSON(#"{"type":"ConfigureFailure"}"#)
        XCTAssertFalse(service.isConfigurePending)
        XCTAssertTrue(service.activeConfiguredKeyterms.isEmpty)
    }

    // MARK: - Test 23..25 + 20 Seviyeli Fonksiyonel & Stres Doğrulaması

    func test23_EmptyPagesHandledSafelyInPageIndexTable() {
        // Sayfa 0 ve Sayfa 2 dolu, Sayfa 1 boş
        let tokens = makeMultiPageTokens(pages: [["birinci", "kelime"], [], ["ucuncu", "kelime"]])
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        XCTAssertEqual(engine.processTranscript("birinci", source: .deepgram)?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("kelime", source: .deepgram)?.newWordIndex, 1)
    }

    func test24_25_LongDocumentStressLatencyAndDeterministicReplay() {
        // 15 sayfa x 100 kelime = 1.500 kelimelik çok sayfalı PDF
        let pages: [[String]] = (0..<15).map { p in
            (0..<100).map { w in "sayfa\(p)kelime\(w)" }
        }
        let tokens = makeMultiPageTokens(pages: pages)

        func runReplay() -> (indices: [Int], latenciesMs: [Double], pageViolations: Int) {
            let engine = WordMatcherEngine()
            engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
            var indices: [Int] = []
            var latencies: [Double] = []
            var pageViolations = 0
            var lastPage = 0
            let base = Date(timeIntervalSince1970: 1_700_000_000)

            for i in 0..<300 {
                let ts = base.addingTimeInterval(Double(i) * 0.25)
                if let u = engine.processTranscript(tokens[i].rawText, isFinal: (i % 3 == 0), source: .deepgram, now: ts) {
                    indices.append(u.newWordIndex)
                    latencies.append(engine.lastMatchLatencyMs)
                    let p = tokens[u.newWordIndex].pageIndex
                    if abs(p - lastPage) >= 2 {
                        pageViolations += 1
                    }
                    lastPage = p
                }
            }
            return (indices, latencies, pageViolations)
        }

        let r1 = runReplay()
        let r2 = runReplay()

        // TEST 25: Deterministik tekrar
        XCTAssertEqual(r1.indices, r2.indices, "Aynı STT akışı birebir aynı takip sonucunu üretmeli")
        XCTAssertEqual(r1.indices.count, 300)
        XCTAssertEqual(r1.pageViolations, 0, "Stres testinde sayfa sınırı ihlali olmamalı")

        // TEST 24: p95 matcher gecikmesi < 5 ms (tek iPhone üzerinde gerçek zamanlı bütçe)
        let sortedLat = r1.latenciesMs.sorted()
        let p95 = sortedLat[min(sortedLat.count - 1, Int(Double(sortedLat.count) * 0.95))]
        XCTAssertLessThan(p95, 5.0, "1.500 kelimelik belgede p95 eşleşme gecikmesi 5 ms altında kalmalı")
    }

    func test21_PDFReplacementResetsMatcherAndNeverUsesOldTokens() {
        let docA = makeMultiPageTokens(pages: [["alfa", "beta", "gama", "delta"]])
        let docB = makeMultiPageTokens(pages: [["kirmizi", "mavi", "yesil", "sari"]])
        let engine = WordMatcherEngine()
        engine.configure(tokens: docA, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        XCTAssertEqual(engine.processTranscript("alfa beta", source: .deepgram)?.newWordIndex, 1)

        // PDF B yuklenince eski PDF A transkripti yeni PDF'i hareket ettirmemeli
        engine.configure(tokens: docB, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        XCTAssertNil(engine.processTranscript("gama delta", source: .deepgram))
        XCTAssertEqual(engine.processTranscript("kirmizi mavi", source: .deepgram)?.newWordIndex, 1)
    }

    func testDeepgramSpeechFinalFlagParsedAsFinal() {
        let service = DeepgramWebSocketService()
        var received: [(String, Bool)] = []
        service.start(
            apiKey: "test",
            language: .turkish,
            onTranscript: { text, isFinal in received.append((text, isFinal)) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()
        var speechFinalCount = 0
        service.onSpeechFinal = { speechFinalCount += 1 }
        service.parseDeepgramJSON(#"{"is_final":false,"speech_final":true,"channel":{"alternatives":[{"transcript":"merhaba"}]}}"#)
        XCTAssertEqual(received.last?.0, "merhaba")
        XCTAssertEqual(received.last?.1, false, "is_final ve speech_final birbirinden bağımsız korunmalı")
        XCTAssertEqual(speechFinalCount, 1)
    }
}
