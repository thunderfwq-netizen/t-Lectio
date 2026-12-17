import AVFAudio
import XCTest
@testable import PDFTakip

/// 20 seviyeli fonksiyonel test matrisi, 20 seviyeli tek-iPhone stres testi matrisi
/// ve 5 kritik olay silsilesi (domino etkisi) testi.
/// Tüm testler deterministiktir (sıfır ağ çağrısı, enjekte edilebilir saat).
final class TwentyLevelMatrixAndDominoTests: XCTestCase {

    // MARK: - Yardımcılar

    private func buildPages(pageCount: Int, wordsPerPage: Int, repeatTokenEvery: Int = 0) -> [WordToken] {
        var tokens: [WordToken] = []
        tokens.reserveCapacity(pageCount * wordsPerPage)
        var idx = 0
        for p in 0..<pageCount {
            for w in 0..<wordsPerPage {
                let raw: String
                if repeatTokenEvery > 0 && w > 0 && w % repeatTokenEvery == 0 {
                    raw = "insan"
                } else {
                    raw = "sayfa\(p)kelime\(w)"
                }
                let norm = TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR")
                tokens.append(
                    WordToken(
                        id: idx,
                        index: idx,
                        pageIndex: p,
                        rawText: raw,
                        normalizedText: norm,
                        bounds: CGRect(x: 12, y: CGFloat(12 + w * 14), width: 48, height: 12),
                        sentenceIndex: p
                    )
                )
                idx += 1
            }
        }
        return tokens
    }

    private func makeTokens(from pages: [[String]]) -> [WordToken] {
        var tokens: [WordToken] = []
        var idx = 0
        for (p, words) in pages.enumerated() {
            for raw in words {
                tokens.append(
                    WordToken(
                        id: idx,
                        index: idx,
                        pageIndex: p,
                        rawText: raw,
                        normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR"),
                        bounds: .zero,
                        sentenceIndex: p
                    )
                )
                idx += 1
            }
        }
        return tokens
    }

    private func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let pos = min(sorted.count - 1, max(0, Int(Double(sorted.count - 1) * p)))
        return sorted[pos]
    }

    // MARK: - 20 SEVİYELİ FONKSİYONEL TEST MATRİSİ

    // 1. Kolay: Normal akıcı okuma
    func testFunctional_L01_Kolay_NormalOkuma() {
        let words = ["güneşli", "bir", "sabah", "erkenden", "yola", "çıktık"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        for (i, w) in words.enumerated() {
            let u = engine.processTranscript(w, isFinal: true, source: .deepgram, now: t0.addingTimeInterval(Double(i) * 0.35))
            XCTAssertEqual(u?.newWordIndex, i)
        }
    }

    // 2. Kolay+: Kısa duraksamalar
    func testFunctional_L02_KolayPlus_KisaDuraksamalar() {
        let words = ["kitap", "okumak", "zihni", "dinlendirir", "ve", "geliştirir"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("kitap okumak", source: .deepgram, now: t0)?.newWordIndex, 1)
        // 3.5 sn sessiz duraksama ardından devam
        XCTAssertEqual(engine.processTranscript("zihni dinlendirir", source: .deepgram, now: t0.addingTimeInterval(3.5))?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // 3. Kolay++: Tek kelime tekrarları (kekeleme / tereddüt)
    func testFunctional_L03_KolayPlusPlus_TekKelimeTekrarlari() {
        let words = ["bilgisayar", "mühendisliği", "temel", "kavramları"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        engine.updateTuning(strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR", speechTolerance: .articulatory)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("bilgisayar bilgisayar", source: .deepgram, now: t0)?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("mühendisliği", source: .deepgram, now: t0.addingTimeInterval(0.4))?.newWordIndex, 1)
    }

    // 4. Kolay+++: Küçük telaffuz / tek harf STT hataları
    func testFunctional_L04_KolayPlus3_KucukTelaffuzHatalari() {
        let words = ["cumhuriyet", "döneminde", "eğitim", "reformları", "yapılmıştır"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("cumhuryet", source: .deepgram, now: t0)?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("dönemnde", source: .deepgram, now: t0.addingTimeInterval(0.4))?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("eğitim reformları", source: .deepgram, now: t0.addingTimeInterval(0.9))?.newWordIndex, 3)
    }

    // 5. Orta: Kelime atlama
    func testFunctional_L05_Orta_KelimeAtlama() {
        let words = ["tarihsel", "süreçte", "ekonomik", "politik", "değişimler", "yaşanmıştır"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("tarihsel", source: .deepgram, now: t0)
        // "süreçte" ve "ekonomik" atlanıp "politik değişimler" okunur
        let u = engine.processTranscript("tarihsel değişimler", source: .deepgram, now: t0.addingTimeInterval(0.6))
        XCTAssertNotNil(u)
        XCTAssertGreaterThanOrEqual(u?.newWordIndex ?? -1, 4)
    }

    // 6. Orta+: Kısmi STT hataları ve canlı ön-ek yakalama
    func testFunctional_L06_OrtaPlus_CanliOnEkYakalama() {
        let words = ["gerçekleştirilen", "araştırmalar", "sonucunda"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let u = engine.processTranscript("gerç", isFinal: false, source: .deepgram)
        XCTAssertEqual(u?.newWordIndex, 0, "4 harfli canlı ön-ek uzun kelimede düşük gecikmeyle eşleşmeli")
    }

    // 7. Orta++: Tekrarlanan kelime yoğunluğu
    func testFunctional_L07_OrtaPlusPlus_TekrarlananKelimeYogunlugu() {
        let words = ["insan", "doğası", "gereği", "insan", "toplum", "içinde", "insan", "olarak", "yaşar"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("insan doğası", source: .deepgram, now: t0)?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("gereği insan", source: .deepgram, now: t0.addingTimeInterval(0.5))?.newWordIndex, 3)
        XCTAssertEqual(engine.processTranscript("toplum içinde", source: .deepgram, now: t0.addingTimeInterval(1.0))?.newWordIndex, 5)
        XCTAssertEqual(engine.processTranscript("insan olarak", source: .deepgram, now: t0.addingTimeInterval(1.5))?.newWordIndex, 7)
    }

    // 8. Orta+++: Okuma hızının değişmesi (yavaş -> hızlı)
    func testFunctional_L08_OrtaPlus3_OkumaHiziDegisimi() {
        let words = (0..<12).map { "kavram\($0)" }
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        var t = 0.0
        for i in 0..<12 {
            t += (i < 6) ? 1.2 : 0.12
            let u = engine.processTranscript(words[i], source: .deepgram, now: t0.addingTimeInterval(t))
            XCTAssertEqual(u?.newWordIndex, i)
        }
    }

    // 9. Zor: Sayfa sınırında uzun duraksama sonrası doğal geçiş
    func testFunctional_L09_Zor_SayfaSinirindaUzunDuraksama() {
        let p0 = (0..<20).map { "s0w\($0)" }
        let p1 = ["yeni", "sayfa", "başlıyor", "devam"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [p0, p1]), startIndex: 18, localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("s0w18 s0w19", source: .deepgram, now: t0)?.newWordIndex, 19)
        // 5 saniyelik sayfa çevirme duraksaması ardından yeni sayfa
        XCTAssertEqual(engine.processTranscript("yeni sayfa", source: .deepgram, now: t0.addingTimeInterval(5.0))?.newWordIndex, 21)
    }

    // 10. Zor+: STT interim/final revizyon çakışması
    func testFunctional_L10_ZorPlus_InterimFinalRevizyonCakismasi() {
        let words = ["sistem", "tasarımı", "modüler", "sistem", "yapısı"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("sistem", isFinal: false, source: .deepgram, now: t0)?.newWordIndex, 0)
        XCTAssertNil(engine.processTranscript("sistem", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.15)))
        XCTAssertEqual(engine.processTranscript("tasarımı", isFinal: false, source: .deepgram, now: t0.addingTimeInterval(0.3))?.newWordIndex, 1)
    }

    // 11. Zor++: PDF dışı konuşma ve tekrar metne dönme
    func testFunctional_L11_ZorPlusPlus_PDFDisiVeMetneDonus() {
        let words = ["fizik", "kanunları", "doğadaki", "hareketleri", "açıklar", "ve", "ölçer"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("fizik kanunları", source: .deepgram, now: t0)
        _ = engine.processTranscript("pencereyi kapatır mısınız", source: .deepgram, now: t0.addingTimeInterval(4.5))
        _ = engine.processTranscript("dışarıdan çok gürültü geliyor", source: .deepgram, now: t0.addingTimeInterval(6.0))
        _ = engine.processTranscript("şimdi konumuza dönelim", source: .deepgram, now: t0.addingTimeInterval(7.5))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)
        let back = engine.processTranscript("doğadaki hareketleri", source: .deepgram, now: t0.addingTimeInterval(8.2))
        XCTAssertEqual(back?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // 12. Zor+++: Geri okuma ve tekrarlı bağlam koruması
    func testFunctional_L12_ZorPlus3_GeriOkumaVeTekrarliBaglam() {
        let words = [
            "özel", "kavram", "tanımı", "burada", "verilir",
            "sonra", "örnek", "üzerinden", "detaylı", "inceleme",
            "yapılır", "ardından", "farklı", "bir", "yaklaşım",
            "sunulur", "ve", "karşılaştırma", "tablosu", "oluşturulur",
            "böylece", "öğrenme", "kalıcı", "hale", "gelir"
        ]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        for i in 0..<22 {
            _ = engine.processTranscript(words[i], source: .deepgram, now: t0.addingTimeInterval(Double(i) * 0.25))
        }
        // 2 kelimeyle geri dönüş engellenmeli
        XCTAssertNil(engine.processTranscript("özel kavram", source: .deepgram, now: t0.addingTimeInterval(10.0)))
        // 3'lü güçlü trigram (son 16 yankı dışında, -35 içinde) ile gerçek geri okuma kabul edilmeli
        let back = engine.processTranscript("özel kavram tanımı", source: .deepgram, now: t0.addingTimeInterval(11.0))
        XCTAssertEqual(back?.newWordIndex, 2)
    }

    // 13. Ekstrem: Yoğun Apple Speech kümülatif partial revizyonu
    func testFunctional_L13_Ekstrem_YogunAppleSpeechRevizyonu() {
        let words = ["kapsamlı", "analiz", "raporu", "kapsamlı", "sonuçlar", "içerir"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("kapsamli analiz", isFinal: false, source: .appleSpeech, now: t0)?.newWordIndex, 1)
        // Kümülatif revizyon aynı uzunluk ve aynı kuyrukla tekrar gelir
        XCTAssertNil(engine.processTranscript("kapsamlı analiz", isFinal: false, source: .appleSpeech, now: t0.addingTimeInterval(0.3)))
        XCTAssertEqual(engine.processTranscript("kapsamlı analiz raporu", isFinal: false, source: .appleSpeech, now: t0.addingTimeInterval(0.6))?.newWordIndex, 2)
    }

    // 14. Ekstrem+: Ağ gecikmesi ve yeniden bağlantı sonrası stall toparlama
    func testFunctional_L14_EkstremPlus_AgGecikmesiVeToparlama() {
        let words = (0..<30).map { "madde\($0)" }
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("madde0 madde1", source: .deepgram, now: t0)
        // 5 sn kesinti sırasında okuyucu madde10-11-12'ye ilerlemiş
        let rec = engine.processTranscript("madde10 madde11 madde12", source: .deepgram, now: t0.addingTimeInterval(5.0))
        XCTAssertEqual(rec?.newWordIndex, 12)
    }

    // 15. Ekstrem++: Çok sayıda benzer kelime ve Türkçe ek varyasyonu
    func testFunctional_L15_EkstremPlusPlus_BenzerKelimelerVeTurkceEkler() {
        let words = ["kitaplar", "kitaplık", "kitapçı", "kitabın", "kitapçık"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        for (i, w) in words.enumerated() {
            let u = engine.processTranscript(w, source: .deepgram, now: t0.addingTimeInterval(Double(i) * 0.4))
            XCTAssertEqual(u?.newWordIndex, i)
        }
    }

    // 16. Ekstrem+++: Ses kalitesi düşüşü / bozuk fonetik + yoğun tekrar
    func testFunctional_L16_EkstremPlus3_DusukSesKalitesiVeTekrar() {
        let words = ["elektrik", "devreleri", "direnc", "akim", "gerilim", "iliskisi"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        engine.updateTuning(strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR", classroomMode: true, speechTolerance: .articulatory)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("elektirik devreler", source: .deepgram, now: t0)?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("direnc akim", source: .deepgram, now: t0.addingTimeInterval(0.6))?.newWordIndex, 3)
    }

    // 17. Ekstrem+++++: Çoklu olumsuz koşul (sayfa sınırı + off-text + dolgu + geri okuma girişimi)
    func testFunctional_L17_EkstremPlus5_CokluOlumsuzKosul() {
        let p0 = (0..<35).map { "bolum0k\($0)" }
        let p1 = ["bolum1bas", "ikinci", "satir"] + (3..<30).map { "bolum1k\($0)" }
        let p2 = ["bolum2bas", "ucuncu", "satir"] + (3..<20).map { "bolum2k\($0)" }
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [p0, p1, p2]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(engine.processTranscript("bolum0k0 bolum0k1", source: .deepgram, now: t0)?.newWordIndex, 1)
        // Dolgu + 2 sayfa öteye sıçrama girişimi engellenmeli
        XCTAssertNil(engine.processTranscript("eee bolum2bas ucuncu satir", source: .deepgram, now: t0.addingTimeInterval(4.5)))
        // Sayfa ortasında sonraki sayfaya 2 kelimeyle geçilememeli
        XCTAssertNil(engine.processTranscript("bolum1bas ikinci", source: .deepgram, now: t0.addingTimeInterval(5.5)))
        // Aynı sayfada normal devam
        XCTAssertEqual(engine.processTranscript("bolum0k2 bolum0k3", source: .deepgram, now: t0.addingTimeInterval(6.0))?.newWordIndex, 3)
    }

    // 18. Geçiş: Kolay -> Orta
    func testFunctional_L18_Gecis_KolayToOrta() {
        let words = ["birinci", "ikinci", "ucuncu", "dorduncu", "besinci", "altinci", "yedinci"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("birinci ikinci", source: .deepgram, now: t0)?.newWordIndex, 1)
        // Hatalı okuma + atlama
        let u = engine.processTranscript("ucuncu besinci", source: .deepgram, now: t0.addingTimeInterval(0.5))
        XCTAssertEqual(u?.newWordIndex, 4)
    }

    // 19. Geçiş: Orta -> Zor
    func testFunctional_L19_Gecis_OrtaToZor() {
        let p0 = ["insan", "zaman", "hayat", "insan", "yolculuk", "biter"]
        let p1 = ["yeni", "sayfa", "insan", "hayat", "baslar"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [p0, p1]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("insan zaman", source: .deepgram, now: t0)?.newWordIndex, 1)
        XCTAssertEqual(engine.processTranscript("hayat insan", source: .deepgram, now: t0.addingTimeInterval(0.4))?.newWordIndex, 3)
        XCTAssertEqual(engine.processTranscript("yolculuk biter", source: .deepgram, now: t0.addingTimeInterval(0.8))?.newWordIndex, 5)
        XCTAssertEqual(engine.processTranscript("yeni sayfa", source: .deepgram, now: t0.addingTimeInterval(1.2))?.newWordIndex, 7)
    }

    // 20. Geçiş: Zor -> Ekstrem
    func testFunctional_L20_Gecis_ZorToEkstrem() {
        let p0 = (0..<30).map { "paragraf\($0)" }
        let p1 = ["sonraki", "sayfa", "ozeti", "baslar"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [p0, p1]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("paragraf0 paragraf1", source: .deepgram, now: t0)
        // PDF dışı konuşma
        _ = engine.processTranscript("notlarinizi kontrol edin", source: .deepgram, now: t0.addingTimeInterval(4.5))
        _ = engine.processTranscript("sorusu olan parmak kaldirsin", source: .deepgram, now: t0.addingTimeInterval(6.0))
        _ = engine.processTranscript("devam etmeden once dinleyin", source: .deepgram, now: t0.addingTimeInterval(7.5))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)
        // Metne dönüş
        let back = engine.processTranscript("paragraf2 paragraf3", source: .deepgram, now: t0.addingTimeInterval(8.1))
        XCTAssertEqual(back?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - 20 SEVİYELİ TEK-IPHONE STRES TESTİ MATRİSİ

    private func runStressLevel(
        level: Int,
        pageCount: Int,
        wordsPerPage: Int,
        repeatEvery: Int,
        injectOffTextEvery: Int,
        injectInterimDuplicates: Bool
    ) {
        let tokens = buildPages(pageCount: pageCount, wordsPerPage: wordsPerPage, repeatTokenEvery: repeatEvery)
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, strictness: 0.78, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        var latencies: [Double] = []
        var pageViolations = 0
        var lastPage = 0
        var matchedCount = 0
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let steps = min(tokens.count, 120 + level * 15)

        for i in 0..<steps {
            let ts = base.addingTimeInterval(Double(i) * 0.22)
            if injectInterimDuplicates {
                _ = engine.processTranscript(tokens[i].rawText, isFinal: false, source: .deepgram, now: ts)
            }
            if let u = engine.processTranscript(tokens[i].rawText, isFinal: true, source: .deepgram, now: ts.addingTimeInterval(0.05)) {
                matchedCount += 1
                latencies.append(engine.lastMatchLatencyMs)
                let p = tokens[u.newWordIndex].pageIndex
                if abs(p - lastPage) >= 2 {
                    pageViolations += 1
                }
                lastPage = p
            }
            if injectOffTextEvery > 0 && i > 0 && i % injectOffTextEvery == 0 {
                _ = engine.processTranscript("eee", isFinal: false, source: .deepgram, now: ts.addingTimeInterval(0.1))
            }
        }

        let p95 = percentile(latencies, 0.95)
        XCTAssertEqual(pageViolations, 0, "Stres Seviye \(level): Sayfa sınırı ihlali olmamalı")
        XCTAssertGreaterThan(matchedCount, steps / 3, "Stres Seviye \(level): Takip kilitlenmemeli")
        XCTAssertLessThan(p95, 8.0, "Stres Seviye \(level): p95 gecikme bütçe altında kalmalı")
    }

    func testStress_All20Levels_SingleDeviceReliabilityAndLatency() {
        for level in 1...20 {
            let pages = min(20, 2 + level)
            let wpp = 50 + (level * 5)
            let rep = (level >= 7) ? 12 : 0
            let offText = (level >= 11) ? 25 : 0
            let dup = (level >= 10)
            runStressLevel(
                level: level,
                pageCount: pages,
                wordsPerPage: wpp,
                repeatEvery: rep,
                injectOffTextEvery: offText,
                injectInterimDuplicates: dup
            )
        }
    }

    // MARK: - 5 KRİTİK OLAY SİLSİLESİ (DOMİNO ETKİSİ) TESTİ

    func testDomino_01_STTLatencyToStallProtection() {
        let tokens = buildPages(pageCount: 3, wordsPerPage: 40)
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("sayfa0kelime0", source: .deepgram, now: t0)
        // Gecikmeli gelen bağlam aynı sayfada temiz yakalanır, uzak sayfaya sıçramaz
        let u = engine.processTranscript("sayfa0kelime10 sayfa0kelime11", source: .deepgram, now: t0.addingTimeInterval(4.5))
        XCTAssertEqual(u?.newWordIndex, 11)
    }

    func testDomino_02_InterimRevisionDoubleProcessProtection() {
        let words = ["kalite", "kontrol", "süreci", "kalite", "standardı"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("kalite", isFinal: false, source: .deepgram, now: t0)?.newWordIndex, 0)
        XCTAssertNil(engine.processTranscript("kalite", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.2)))
    }

    func testDomino_03_SilenceAndFillerNeverCauseOffTextFalseAlarm() {
        let words = ["deney", "sonuçları", "tabloda", "gösterilmiştir"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [words]), localeIdentifier: "tr_TR")
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        _ = engine.processTranscript("deney", source: .deepgram, now: t0)
        _ = engine.processTranscript("eee ııı hmm", source: .deepgram, now: t0.addingTimeInterval(5.0))
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    func testDomino_04_PageTurnKeytermsChangeAndSTTRevisionNeverMisaligns() {
        let p0 = (0..<20).map { "s0k\($0)" }
        let p1 = ["yeni", "bölüm", "özeti", "burada", "başlar"]
        let engine = WordMatcherEngine()
        engine.configure(tokens: makeTokens(from: [p0, p1]), startIndex: 18, localeIdentifier: "tr_TR")
        let dg = DeepgramWebSocketService()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(engine.processTranscript("s0k18 s0k19", isFinal: true, source: .deepgram, now: t0)?.newWordIndex, 19)
        // Sayfa geçişinde Configure JSON geçerli "keyterms" anahtarını üretir
        let json = DeepgramWebSocketService.buildConfigureKeytermsJSON(p1)
        XCTAssertTrue(json?.contains("\"keyterms\"") == true)
        dg.parseDeepgramJSON(#"{"type":"ConfigureSuccess"}"#)
        // Sayfa 1 ilk kelimeleri interim + final geldiğinde çift sıçrama olmaz
        XCTAssertEqual(engine.processTranscript("yeni bölüm", isFinal: false, source: .deepgram, now: t0.addingTimeInterval(0.4))?.newWordIndex, 21)
        XCTAssertNil(engine.processTranscript("yeni bölüm", isFinal: true, source: .deepgram, now: t0.addingTimeInterval(0.6)))
    }

    func testDomino_05_AudioProcessorPreservesSignalWithoutNaNOrClipping() {
        let processor = ClassroomAudioProcessor()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512) else {
            XCTFail("Test ses tamponu oluşturulamadı")
            return
        }
        buffer.frameLength = 512
        if let ch = buffer.floatChannelData?[0] {
            for i in 0..<512 {
                ch[i] = 0.25 * sin(2.0 * .pi * 1000.0 * Float(i) / 48_000.0)
            }
        }
        let level = processor.processInPlace(buffer, sampleRate: 48_000, profile: .closeRange)
        XCTAssertTrue(level.isFinite && level >= 0.0 && level <= 1.0)
        if let ch = buffer.floatChannelData?[0] {
            for i in 0..<512 {
                XCTAssertTrue(ch[i].isFinite, "Filtrelenmiş ses örneği NaN/Inf olmamalı")
                XCTAssertLessThanOrEqual(abs(ch[i]), 1.0, "Ses seviyesi [-1, 1] aralığını aşmamalı")
            }
        }
    }
}
