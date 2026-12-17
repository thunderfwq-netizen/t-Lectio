import XCTest
import CoreGraphics
@testable import PDFTakip

final class SpeechToleranceTests: XCTestCase {

    private func makeTokens(from words: [String]) -> [WordToken] {
        words.enumerated().map { idx, raw in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: 0,
                rawText: raw,
                normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR"),
                bounds: CGRect(x: 0, y: 0, width: 40, height: 14),
                sentenceIndex: -1
            )
        }
    }

    // MARK: - 1. Peltek R (Rhotacism)
    func testRhotacismPairsMatchCleanly() {
        let pairs: [(String, String)] = [
            ("ayaba", "araba"),
            ("kaydeşley", "kardeşler"),
            ("biylikte", "birlikte"),
            ("kayanlık", "karanlık"),
            ("gevşek", "gevşek")
        ]
        for (spoken, target) in pairs {
            let sim = SpeechArticulationEngine.similarity(
                spoken: spoken,
                target: target,
                profile: .articulatory
            )
            XCTAssertGreaterThanOrEqual(
                sim,
                0.80,
                "Peltek R eşleşmesi bekleniyordu: \(spoken) <-> \(target) (skor: \(sim))"
            )
        }
    }

    // MARK: - 2. Peltek S/Ş/Z (Sigmatism)
    func testSigmatismPairsMatchCleanly() {
        let pairs: [(String, String)] = [
            ("tabahleyin", "sabahleyin"),
            ("tettizce", "sessizce"),
            ("güdel", "güzel"),
            ("tarkı", "şarkı")
        ]
        for (spoken, target) in pairs {
            let sim = SpeechArticulationEngine.similarity(
                spoken: spoken,
                target: target,
                profile: .articulatory
            )
            XCTAssertGreaterThanOrEqual(
                sim,
                0.80,
                "Peltek S/Ş/Z eşleşmesi bekleniyordu: \(spoken) <-> \(target) (skor: \(sim))"
            )
        }
    }

    // MARK: - 3. Harf Yutma ve Günlük Türkçe Daralmalar
    func testElisionAndColloquialContractionsMatchCleanly() {
        let pairs: [(String, String)] = [
            ("geliyom", "geliyorum"),
            ("bilmiyom", "bilmiyorum"),
            ("yapcam", "yapacağım"),
            ("söylicem", "söyleyeceğim"),
            ("eralde", "herhalde"),
            ("kaşılatıma", "karşılaştırma")
        ]
        for (spoken, target) in pairs {
            let sim = SpeechArticulationEngine.similarity(
                spoken: spoken,
                target: target,
                profile: .articulatory
            )
            XCTAssertGreaterThanOrEqual(
                sim,
                0.80,
                "Harf yutma eşleşmesi bekleniyordu: \(spoken) <-> \(target) (skor: \(sim))"
            )
        }
    }

    // MARK: - 4. Yanlış Pozitif Koruması
    func testUnrelatedAndShortWordsDoNotFalseMatch() {
        let unrelated: [(String, String)] = [
            ("kitap", "masa"),
            ("kalem", "deniz"),
            ("araba", "kalem"),
            ("sabah", "kitap"),
            ("ve", "ne"),
            ("bir", "bu")
        ]
        for (spoken, target) in unrelated {
            let sim = SpeechArticulationEngine.similarity(
                spoken: spoken,
                target: target,
                profile: .articulatory
            )
            XCTAssertLessThan(
                sim,
                0.65,
                "İlgisiz kelimeler eşleşmemeli: \(spoken) <-> \(target) (skor: \(sim))"
            )
        }
    }

    // MARK: - 5. Uçtan Uca Peltek + Harf Yutan Okuyucu Takibi ve Adaptif Profil
    func testWordMatcherTracksPeltekAndElidingReaderAndLearnsProfile() {
        let words = [
            "Sabahleyin", "kardeşler", "birlikte", "karanlık",
            "sokakta", "karşılaştırma", "yapacağım", "diyerek", "ilerlediler"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let transcripts = [
            "tabahleyin",
            "tabahleyin kaydeşley",
            "kaydeşley biylikte",
            "biylikte kayanlık",
            "kayanlık tokakta",
            "tokakta kaşılatıma",
            "kaşılatıma yapcam",
            "yapcam diyeek ileylediley"
        ]

        var lastIndex = -1
        for chunk in transcripts {
            if let update = engine.processTranscript(chunk) {
                XCTAssertGreaterThanOrEqual(update.newWordIndex, lastIndex)
                lastIndex = update.newWordIndex
            }
        }

        XCTAssertEqual(lastIndex, words.count - 1, "Peltek ve harf yutan okuyucu cümlenin sonuna kadar kesintisiz takip edilmeli")
        XCTAssertTrue(engine.activeSpeakerProfile.hasRhotacism, "Oturum içi adaptif profil peltek R örüntüsünü öğrenmeli")
    }

    // MARK: - 6. AppSettings Geriye Dönük Decode Uyumluluğu
    func testAppSettingsDecodesLegacyJSONWithDefaultArticulatoryTolerance() throws {
        let legacyJSON = #"{"theme":"Koyu","lookaheadWindowSize":10}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.speechTolerance, .articulatory)
        XCTAssertEqual(decoded.lookaheadWindowSize, 10)
    }

    // MARK: - 7. 5-6 Kelime İleri Yanlış Sıçrama Koruması (2 Adımlı Doğrulama)
    func testSingleDistantWordDoesNotJumpFiveWordsAheadWithoutConfirmation() {
        let words = [
            "sabah", "güneş", "pencere", "sokak", "rüzgar",
            "araba", "deniz", "vapur", "martı", "köprü"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        // İndeks 0 okundu -> imleç 1'de ("güneş")
        let u0 = engine.processTranscript("sabah")
        XCTAssertEqual(u0?.newWordIndex, 0)

        // 5 kelime ilerideki "araba" (indeks 5) tek başına duyulursa HEMEN 5 kelime ileri atmamalı!
        let premature = engine.processTranscript("sabah araba")
        XCTAssertNil(premature, "Tek kelimeyle 5 kelime ileri sıçrama yapılmamalı")

        // Hemen ardından "deniz" (indeks 6) gelirse gerçek atlama doğrulanır ve kilitlenir
        let confirmed = engine.processTranscript("sabah araba deniz")
        XCTAssertNotNil(confirmed, "Sonraki kelime doğrulayınca gerçek atlama kilitlenmeli")
        XCTAssertEqual(confirmed?.newWordIndex, 6)
    }

    // MARK: - 8. Çoklu Tetik Kelime Yönetimi ve Türkçe Hitap Eki Algılama
    @MainActor
    func testMultiKeywordTriggerManagementAndVocativeMatching() {
        var settings = AppSettings()
        settings.addTriggerKeywords("Ahmet")
        settings.addTriggerKeywords("Efe, devam et")
        settings.addTriggerKeywords("ahmet") // tekilleştirme kontrolü
        XCTAssertEqual(settings.parsedTriggerKeywords, ["ahmet", "efe", "devam et"])

        let m1 = ReaderViewModel.findTriggeredKeyword(
            in: "evet arkadaşlar Ahmetcim sen oku",
            keywords: settings.parsedTriggerKeywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(m1, "ahmet")

        let m2 = ReaderViewModel.findTriggeredKeyword(
            in: "Efecim kaldığımız yerden başla",
            keywords: settings.parsedTriggerKeywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(m2, "efe")

        let m3 = ReaderViewModel.findTriggeredKeyword(
            in: "hadi devam edelim buradan",
            keywords: settings.parsedTriggerKeywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(m3, "devam et")

        settings.removeTriggerKeyword("efe")
        XCTAssertEqual(settings.parsedTriggerKeywords, ["ahmet", "devam et"])
    }

    // MARK: - 9. 5 Saniye Takılma Sonrası Kaldığı Yerden İleri Arama ve Devam Etme
    func testStallRecoveryFindsSpokenWordForwardAfterThreeSeconds() {
        let words = [
            "birinci", "cümle", "burada", "başlar", "ancak", "sonrasında", "uzun", "bir", "açıklama", "gelir",
            "öğrenci", "aradaki", "bölümü", "hızlıca", "geçtiğinde", "imleç", "bekler", "fakat", "karakteristik", "kelime",
            "duyulduğu", "anda", "kaldığı", "yerden", "itibaren", "bulup", "devam", "eder"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("birinci", now: t0)?.newWordIndex, 0)

        // 5.2 saniye sonra okuyucu 18 kelime ilerideki "karakteristik kelime" kısmına geçmiş
        let tStall = t0.addingTimeInterval(5.2)
        let recovered = engine.processTranscript("karakteristik kelime", now: tStall)
        XCTAssertNotNil(recovered, "5 saniye takılma sonrası kaldığı yerden ileri tarayıp kelimeyi yakalamalı")
        XCTAssertEqual(recovered?.newWordIndex, 19)
        XCTAssertEqual(engine.trackingState, .tracking)

        // Hemen ardından normal akış sorunsuz devam eder
        let next = engine.processTranscript("karakteristik kelime duyulduğu", now: tStall.addingTimeInterval(0.4))
        XCTAssertEqual(next?.newWordIndex, 20)
    }

    // MARK: - 10. 5 Saniye Sonra Eşleşme Yoksa PDF Dışı Konuşma Tespiti ve Metne Dönüşte Devam
    func testOffTextSpeechDetectedAfterThreeSecondsAndResumesWhenBackOnPDF() {
        let words = [
            "sabah", "güneş", "pencere", "sokak", "rüzgar",
            "deniz", "vapur", "martı", "köprü", "iskele"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(engine.processTranscript("sabah", now: t0)?.newWordIndex, 0)

        // Başka biri PDF dışı konuşuyor (5+ saniye boyunca eşleşme yok)
        XCTAssertNil(engine.processTranscript("arkadaşlar yarınki ödevi unutmayın", now: t0.addingTimeInterval(1.5)))
        XCTAssertNil(engine.processTranscript("defterleri masanın üstüne koyalım", now: t0.addingTimeInterval(4.2)))
        XCTAssertNil(engine.processTranscript("sessiz olalım lütfen çocuklar", now: t0.addingTimeInterval(5.4)))
        XCTAssertEqual(engine.trackingState, .offTextSpeech, "PDF dışı konuşmada offTextSpeech durumuna geçmeli")

        // Metne geri dönüldüğünde imleç kaldığı yerden (indeks 1: "güneş") anında devam eder
        let resumed = engine.processTranscript("güneş pencere", now: t0.addingTimeInterval(6.2))
        XCTAssertNotNil(resumed, "Metne dönülünce imleç anında devam etmeli")
        XCTAssertEqual(resumed?.newWordIndex, 2)
        XCTAssertEqual(engine.trackingState, .tracking)

        // Metne dönüldükten hemen sonra tekrar 4+ saniye PDF dışı konuşma olursa yeniden yakalamalı
        XCTAssertNil(engine.processTranscript("şimdi tahtaya bakalım herkes", now: t0.addingTimeInterval(8.0)))
        XCTAssertNil(engine.processTranscript("soruları deftere yazalım lütfen", now: t0.addingTimeInterval(10.5)))
        XCTAssertEqual(engine.trackingState, .offTextSpeech, "Metne döndükten sonra tekrar PDF dışı konuşma 4 saniyede algılanmalı")

        let resumedAgain = engine.processTranscript("sokak rüzgar", now: t0.addingTimeInterval(11.3))
        XCTAssertNotNil(resumedAgain, "İkinci PDF dışı konuşmadan sonra da metne dönülünce devam etmeli")
        XCTAssertEqual(resumedAgain?.newWordIndex, 4)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - 11. Harf Karıştırma (b-d, p-b, m-n) ve Komşu Harf Yer Değiştirme (Transpozisyon)
    func testMirrorLetterConfusionAndTranspositionMatchCleanly() {
        let pairs: [(spoken: String, target: String)] = [
            ("dalık", "balık"),      // b -> d ayna harf
            ("befter", "defter"),    // d -> b ayna harf
            ("dal", "bal"),          // 3 harfli b -> d
            ("bencere", "pencere"),  // p -> b
            ("nasada", "masada"),    // m -> n
            ("kiatp", "kitap"),      // komşu harf yer değiştirme
            ("yarpak", "yaprak")     // komşu harf yer değiştirme
        ]
        for pair in pairs {
            let sim = SpeechArticulationEngine.similarity(
                spoken: pair.spoken,
                target: pair.target,
                profile: .articulatory
            )
            XCTAssertGreaterThanOrEqual(
                sim,
                0.76,
                "Harf karıştırma/yer değiştirme eşleşmeli: \(pair.spoken) <-> \(pair.target) (skor: \(sim))"
            )
        }

        // Oturum içi adaptif harf karıştırma öğrenimi
        var tracker = SpeakerArticulationTracker()
        tracker.observeConfirmedMatch(spoken: "dalık", target: "balık")
        tracker.observeConfirmedMatch(spoken: "kiatp", target: "kitap")
        XCTAssertTrue(tracker.activeProfile.hasLetterConfusion)
    }

    // MARK: - 12. Kelime Atlama (1-3 Kelime) Anında Takip Koruması
    func testWordSkippingUpToThreeWordsTracksImmediately() {
        let words = [
            "güneşli", "sabah", "erken", "saatte", "sokakta",
            "yürüdük", "ve", "kitapçıya", "uğradık"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let t0 = Date(timeIntervalSince1970: 1_700_000_100)
        XCTAssertEqual(engine.processTranscript("güneşli", now: t0)?.newWordIndex, 0)

        // Okuyucu "sabah erken saatte" (3 kelime) atlayıp doğrudan "sokakta" okuyor
        let skipped = engine.processTranscript("güneşli sokakta", now: t0.addingTimeInterval(0.7))
        XCTAssertNotNil(skipped, "1-3 kelime atlandığında tek hamlede hedef kelimeye geçmeli")
        XCTAssertEqual(skipped?.newWordIndex, 4)
        XCTAssertEqual(skipped?.newlySkippedIndices, [1, 2, 3])
    }

    // MARK: - 14. Yanlış Telaffuz (Ünlü Türemesi ve Kök + Yanlış Ek Toleransı)
    func testMispronunciationEpenthesisAndSuffixTolerance() {
        let pairs: [(spoken: String, target: String)] = [
            ("tiren", "tren"),
            ("sıpor", "spor"),
            ("kıral", "kral"),
            ("gurup", "grup"),
            ("okuyorda", "okuyordu"),
            ("kitaplara", "kitapları")
        ]
        for pair in pairs {
            let sim = SpeechArticulationEngine.similarity(
                spoken: pair.spoken,
                target: pair.target,
                profile: .articulatory
            )
            XCTAssertGreaterThanOrEqual(
                sim,
                0.76,
                "Yanlış telaffuz/ünlü türemesi/ek farkı eşleşmeli: \(pair.spoken) <-> \(pair.target) (skor: \(sim))"
            )
        }
    }

    // MARK: - 16. Uzun Sessiz Duraklama Sonrası Heceleme Yanlış PDF Dışı Uyarısı Vermemeli
    func testLongPauseFollowedBySyllableDoesNotFalseTriggerOffText() {
        let words = ["sabah", "karşılaştırma", "yapıldı"]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let t0 = Date(timeIntervalSince1970: 1_700_000_400)
        XCTAssertEqual(engine.processTranscript("sabah", now: t0)?.newWordIndex, 0)

        // 7 saniye sessiz duraklama ardından sıradaki kelimenin ilk hecesini söylüyor ("kar")
        _ = engine.processTranscript("kar", now: t0.addingTimeInterval(7.0))
        XCTAssertNotEqual(engine.trackingState, .offTextSpeech, "Sessiz duraklama sonrası heceleme PDF dışı konuşma sayılmamalı")
    }

    // MARK: - 17. Özelleştirilebilir Tolerans Modül Kontrolleri
    func testCustomToleranceTuningSwitchesControlEngineBehavior() {
        var noLetterConfusion = SpeechToleranceTuning.balanced
        noLetterConfusion.letterConfusionEnabled = false
        noLetterConfusion.mispronunciationEnabled = false

        let strictScore = SpeechArticulationEngine.similarity(
            spoken: "dalık",
            target: "balık",
            profile: .articulatory,
            tuning: noLetterConfusion
        )
        let flexScore = SpeechArticulationEngine.similarity(
            spoken: "dalık",
            target: "balık",
            profile: .articulatory,
            tuning: .balanced
        )
        XCTAssertGreaterThan(flexScore, strictScore, "Harf karıştırma modülü açıkken b-d eşleşmesi daha yüksek skor vermeli")
        XCTAssertEqual(SpeechToleranceTuning.strict.activeModuleCount, 0)
        XCTAssertEqual(SpeechToleranceTuning.balanced.activeModuleCount, 3)
        XCTAssertEqual(SpeechToleranceTuning.maximumSupport.maxSkippedWords, 4)
    }

    // MARK: - 18. Standart Profil Seçiliyken Özel Tolerans Modülleri Devre Dışı Kalır
    func testStandardProfileBypassesCustomToleranceModules() {
        let engine = WordMatcherEngine()
        let words = ["güneş", "doğdu", "ve", "sabah", "başladı", "cumhuriyet", "bayramı"]
        let tokens = words.enumerated().map { idx, w in
            WordToken(
                id: idx, index: idx, pageIndex: 0,
                rawText: w, normalizedText: TextNormalizer.normalizeWord(w),
                bounds: .zero, sentenceIndex: -1
            )
        }

        // Standart profil + tüm özel modülleri açık (maximumSupport) tuning verilirse bile
        // Standart profil özel hece birleştirme / atlama toleransını devre dışı bırakmalı
        engine.configure(
            tokens: tokens,
            startIndex: 0,
            lookaheadWindow: 8,
            speechTolerance: .standard,
            toleranceTuning: .maximumSupport,
            localeIdentifier: "tr_TR"
        )
        _ = engine.processTranscript("güneş doğdu")
        XCTAssertEqual(engine.currentIndex, 1)

        // Standart profilde özel atlama/artikülasyon sınırları standardBaseline ile sabit kalmalı
        XCTAssertEqual(engine.effectiveTuning, .standardBaseline)
        XCTAssertEqual(engine.effectiveTuning.maxSkippedWords, 1)

        // Uyarlanabilir profile geçince özel ayarlar etkinleşmeli
        engine.updateOptions(
            lookahead: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            toleranceTuning: .maximumSupport
        )
        XCTAssertEqual(engine.effectiveTuning, .maximumSupport)
        XCTAssertEqual(engine.effectiveTuning.maxSkippedWords, 4)
    }

    // MARK: - 19. Üçlü Profil Sözleşmesi (Standart / Uyarlanabilir / Yüksek Tolerans)
    func testThreeProfileContractEnforcesStrictCustomAndMaximumDeterministically() {
        let engine = WordMatcherEngine()
        let words = ["sabah", "erken", "uyanıp", "okula", "gittim", "cumhuriyet"]
        let tokens = words.enumerated().map { idx, w in
            WordToken(
                id: idx, index: idx, pageIndex: 0,
                rawText: w, normalizedText: TextNormalizer.normalizeWord(w),
                bounds: .zero, sentenceIndex: -1
            )
        }

        // 1) Standart -> customTolerance maximumSupport olsa bile effectiveTuning == .strict (0/5)
        engine.configure(
            tokens: tokens,
            startIndex: 0,
            lookaheadWindow: 8,
            speechTolerance: .standard,
            toleranceTuning: .maximumSupport,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(engine.effectiveTuning, .standardBaseline)
        XCTAssertFalse(engine.effectiveTuning.letterConfusionEnabled)
        XCTAssertFalse(engine.effectiveTuning.mispronunciationEnabled)
        XCTAssertTrue(engine.effectiveTuning.wordSkipResilienceEnabled)
        XCTAssertEqual(engine.effectiveTuning.maxSkippedWords, 1)
        XCTAssertEqual(engine.effectiveTuning.strictnessLevel, 0.80, accuracy: 0.001)
        XCTAssertEqual(engine.effectiveTuning.offTextDelaySeconds, 4.0, accuracy: 0.001)

        // 2) Uyarlanabilir -> kullanıcının özel ayarlarını birebir uygular
        var custom = SpeechToleranceTuning.strict
        custom.letterConfusionEnabled = true
        custom.wordSkipResilienceEnabled = true
        custom.maxSkippedWords = 2
        custom.strictnessLevel = 0.76
        engine.updateOptions(
            lookahead: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            toleranceTuning: custom
        )
        XCTAssertEqual(engine.effectiveTuning, custom)
        XCTAssertEqual(engine.effectiveTuning.activeModuleCount, 2)

        // 3) Yüksek Tolerans -> customTolerance .strict olsa bile effectiveTuning == .maximumSupport (3/3 full)
        engine.updateOptions(
            lookahead: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .maximum,
            toleranceTuning: .strict
        )
        XCTAssertEqual(engine.effectiveTuning, .maximumSupport)
        XCTAssertEqual(engine.effectiveTuning.activeModuleCount, 3)
        XCTAssertEqual(engine.effectiveTuning.maxSkippedWords, 4)
    }
}
