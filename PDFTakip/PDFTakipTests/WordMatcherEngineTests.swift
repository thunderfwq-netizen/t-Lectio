import XCTest
import CoreGraphics
@testable import PDFTakip

final class WordMatcherEngineTests: XCTestCase {

    // MARK: - Yardımcılar
    private func makeTokens(from words: [String], wordsPerPage: Int = 100) -> [WordToken] {
        words.enumerated().map { idx, raw in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: idx / max(1, wordsPerPage),
                rawText: raw,
                normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR"),
                bounds: CGRect(x: 0, y: 0, width: 40, height: 14),
                sentenceIndex: -1
            )
        }
    }

    private func makeEngine(
        words: [String],
        startIndex: Int = 0,
        lookahead: Int = 8,
        classroomMode: Bool = true,
        wideResync: Bool = true
    ) -> WordMatcherEngine {
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: startIndex,
            lookaheadWindow: lookahead,
            classroomMode: classroomMode,
            wideResyncEnabled: wideResync,
            localeIdentifier: "tr_TR"
        )
        return engine
    }

    // MARK: - 1. Temel Sıralı Okuma
    func testSequentialExactReading() {
        let words = ["Türk", "edebiyatında", "roman", "türü", "Tanzimat", "döneminde", "gelişmeye", "başlamıştır"]
        let engine = makeEngine(words: words)

        var spoken = ""
        var lastIndex = -1
        for (i, w) in words.enumerated() {
            spoken = spoken.isEmpty ? w : "\(spoken) \(w)"
            let update = engine.processTranscript(spoken)
            XCTAssertNotNil(update, "Kelime \(i) (\(w)) eşleşmeliydi")
            XCTAssertEqual(update?.newWordIndex, i)
            lastIndex = update?.newWordIndex ?? -1
        }
        XCTAssertEqual(lastIndex, words.count - 1)
    }

    // MARK: - 2. Tekrarlı / Hukuki Metinde Bigram Doğruluğu (No-Skip Regresyon Testi)
    func testRepetitiveLegalTextBigramNoSkip() {
        let clause = ["madde", "hükmü", "gereğince", "taraflar"]
        let words = Array(repeating: clause, count: 12).flatMap { $0 }
        let engine = makeEngine(words: words)

        var exactHits = 0
        var transcript = ""
        for i in 0..<words.count {
            transcript = transcript.isEmpty ? words[i] : "\(transcript) \(words[i])"
            if let update = engine.processTranscript(transcript), update.newWordIndex == i {
                exactHits += 1
            }
        }
        XCTAssertEqual(exactHits, words.count, "Tekrarlı metinde her kelime sırayla %100 eşleşmeli")
    }

    // MARK: - 3. Türkçe Apostrof ve Çekim Eki Kök Eşleşmesi
    func testTurkishSuffixStemMatching() {
        let docWords = ["İstanbul'da", "kitaplarından", "evlerimizdeki", "gelişmelerden"]
        let spokenWords = ["istanbulda", "kitapları", "evlerimizde", "gelişmeler"]
        let engine = makeEngine(words: docWords)

        var transcript = ""
        for (i, spoken) in spokenWords.enumerated() {
            transcript = transcript.isEmpty ? spoken : "\(transcript) \(spoken)"
            let update = engine.processTranscript(transcript)
            XCTAssertEqual(update?.newWordIndex, i, "Türkçe ek varyasyonu '\(spoken)' eşleşmeliydi")
        }
    }

    // MARK: - 4. Yanlış / Boğuk Telaffuz Fonetik İskelet Toleransı
    func testPhoneticMisreadTolerance() {
        let docWords = ["karakter", "psikolojisi", "betimleme", "toplumsal", "gerçekçilik"]
        let misread = ["garakder", "bisikolojisi", "bedimleme", "doblumsal", "gercekcilik"]
        let engine = makeEngine(words: docWords)

        var transcript = ""
        for (i, spoken) in misread.enumerated() {
            transcript = transcript.isEmpty ? spoken : "\(transcript) \(spoken)"
            let update = engine.processTranscript(transcript)
            XCTAssertEqual(update?.newWordIndex, i, "Fonetik benzer '\(spoken)' eşleşmeliydi")
        }
    }

    // MARK: - 5. Atlanan Kelimelerin Doğru Raporlanması
    func testSingleAndMultiWordSkipTracking() {
        let words = ["sabah", "güneş", "pencere", "sokak", "rüzgar", "deniz", "vapur"]
        let engine = makeEngine(words: words)

        let u0 = engine.processTranscript("sabah")
        XCTAssertEqual(u0?.newWordIndex, 0)

        // "güneş" ve "pencere" atlanıp "sokak rüzgar" okunuyor
        let uSkip = engine.processTranscript("sabah sokak rüzgar")
        XCTAssertEqual(uSkip?.newWordIndex, 4)
        XCTAssertEqual(uSkip?.newlySkippedIndices, [1, 2])
    }

    // MARK: - 6. Kısa Bağlaçların Uzaktan Yanlış Sıçrama Yapmaması
    func testShortStopWordDoesNotFalseJump() {
        let words = ["roman", "karakter", "hikaye", "bölüm", "sayfa", "ve", "sonuç"]
        let engine = makeEngine(words: words)

        // İndeks 0'dayken sadece "ve" (indeks 5, mesafe > 2) gelirse atlamamalı
        let update = engine.processTranscript("ve")
        XCTAssertNil(update, "Kısa bağlaç uzak mesafeden yanlış sıçrama yapmamalı")
    }

    // MARK: - 7. Üst Üste Yanlış Okuma Sonrası Hızlı Trigram Toparlanma
    func testConsecutiveMisreadsFastTrigramResync() {
        let vocab = [
            "sabah", "güneş", "pencere", "sokak", "rüzgar", "deniz", "vapur", "martı", "köprü", "iskele",
            "defter", "kalem", "kitap", "sayfa", "cümle", "roman", "öykü", "şiir", "yazar", "okur",
            "bahçe", "ağaç", "yaprak", "çiçek", "toprak", "yağmur", "bulut", "gökyüzü", "yıldız", "gece"
        ]
        let engine = makeEngine(words: vocab, startIndex: 0)

        // 4 üst üste alakasız kelime
        _ = engine.processTranscript("bambaşka")
        _ = engine.processTranscript("bambaşka ilgisiz")
        _ = engine.processTranscript("bambaşka ilgisiz konuşma")
        _ = engine.processTranscript("bambaşka ilgisiz konuşma gürültü")

        // Ardından 24-26 ("toprak yağmur bulut") okunuyor -> geniş trigram resync
        let resync = engine.processTranscript("bambaşka ilgisiz konuşma gürültü toprak yağmur bulut")
        XCTAssertNotNil(resync)
        XCTAssertEqual(resync?.newWordIndex, 26)
        XCTAssertEqual(resync?.wasWideResync, true)
    }

    // MARK: - 8. Geriye Dönük Tekrar Okuma (-30 Kelime Trigram)
    func testBackwardReReadTrigramResync() {
        let vocab = [
            "sabah", "güneş", "pencere", "sokak", "rüzgar", "deniz", "vapur", "martı", "köprü", "iskele",
            "defter", "kalem", "kitap", "sayfa", "cümle", "roman", "öykü", "şiir", "yazar", "okur",
            "bahçe", "ağaç", "yaprak", "çiçek", "toprak", "yağmur", "bulut", "gökyüzü", "yıldız", "gece",
            "zaman", "hafıza", "duygu", "düşünce", "hayal", "gerçek", "anlam", "sözcük", "müzik", "insan",
            "toplum", "kültür", "tarih", "bilim", "sanat", "felsefe", "eğitim", "okul", "sınıf", "öğretmen",
            "öğrenci", "tahta", "sıra", "teneffüs", "ders", "sınav", "başarı", "emek", "yolculuk", "istasyon"
        ]
        let engine = makeEngine(words: vocab, startIndex: 50)

        // Geriye dönüp 18-20 ("yazar okur bahçe") tekrar okunuyor
        _ = engine.processTranscript("yazar")
        _ = engine.processTranscript("yazar okur")
        let backUpdate = engine.processTranscript("yazar okur bahçe")

        XCTAssertNotNil(backUpdate, "Geriye dönük 3'lü trigram yakalanmalıydı")
        XCTAssertEqual(backUpdate?.newWordIndex, 20)
        XCTAssertEqual(backUpdate?.wasWideResync, true)
        XCTAssertEqual(backUpdate?.newlyAdvancedCount, 0, "Geriye dönüş WPM / okunan kelime sayısını şişirmemeli")
    }

    // MARK: - 9. Tekrarlanan Aynı Partial Transkriptin Çift İlerleme Yapmaması
    func testDuplicatePartialTranscriptIgnored() {
        let words = ["kitap", "okumak", "zihni", "açar"]
        let engine = makeEngine(words: words)

        let first = engine.processTranscript("kitap")
        XCTAssertEqual(first?.newWordIndex, 0)

        let duplicate = engine.processTranscript("kitap")
        XCTAssertNil(duplicate, "Aynı partial transkript tekrar ilerleme üretmemeli")
    }

    // MARK: - 10. jump(to:) ve resetTranscriptBuffer() Davranışı
    func testJumpAndResetTranscriptBuffer() {
        let words = ["birinci", "ikinci", "üçüncü", "dördüncü", "beşinci", "altıncı"]
        let engine = makeEngine(words: words)

        engine.jump(to: 3)
        let u3 = engine.processTranscript("dördüncü")
        XCTAssertEqual(u3?.newWordIndex, 3)

        engine.resetTranscriptBuffer()
        let u4 = engine.processTranscript("beşinci")
        XCTAssertEqual(u4?.newWordIndex, 4)
    }

    // MARK: - 11. Belge Sonu ve Boş Belge Güvenliği
    func testEndOfDocumentAndEmptySafety() {
        let emptyEngine = makeEngine(words: [])
        XCTAssertNil(emptyEngine.processTranscript("herhangi bir metin"))

        let engine = makeEngine(words: ["tek", "cümle"])
        XCTAssertEqual(engine.processTranscript("tek")?.newWordIndex, 0)
        XCTAssertEqual(engine.processTranscript("tek cümle")?.newWordIndex, 1)
        XCTAssertNil(engine.processTranscript("tek cümle ekstra kelimeler"))
    }

    // MARK: - 12. TextNormalizer Türkçe I/İ ve Tire Birleştirme
    func testTextNormalizerTurkishIAndHyphenRejoin() {
        XCTAssertEqual(TextNormalizer.normalizeWord("ISPARTA", localeIdentifier: "tr_TR"), "ısparta")
        XCTAssertEqual(TextNormalizer.normalizeWord("İSTANBUL'DA,", localeIdentifier: "tr_TR"), "istanbulda")
        XCTAssertEqual(TextNormalizer.rejoinHyphenatedLines("geliş-\ntirme"), "geliştirme")
        XCTAssertEqual(TextNormalizer.turkishStem("kitaplarından"), "kitap")
    }

    func testRepeatedWordHayatAdvancesToNearestNextOccurrence() {
        let words = [
            "insan", "hayat", "boyunca", "yeni", "seyler", "ogrenir",
            "ve", "sonra", "insan", "hayat", "yolu", "uzar"
        ]
        let tokens = words.enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 12, localeIdentifier: "tr_TR")

        // Ilk "insan" okunduktan sonra "hayat" dendiginde 9. indeksteki ikinci "hayat"a degil, 1. indeksteki en yakin "hayat"a gitmeli
        _ = engine.processTranscript("insan")
        let update = engine.processTranscript("insan hayat")
        XCTAssertEqual(update?.newWordIndex, 1)
    }

    func testNaturalPageTurnAdvancesSmoothly() {
        var tokens: [WordToken] = []
        for i in 0..<10 {
            let w = "kelime\(i)"
            tokens.append(WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0))
        }
        for i in 0..<10 {
            let w = "ikinci\(i)"
            tokens.append(WordToken(id: 10 + i, index: 10 + i, pageIndex: 1, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 1))
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 9, lookaheadWindow: 8, localeIdentifier: "tr_TR")
        let t0 = Date()
        XCTAssertEqual(engine.processTranscript("kelime9", now: t0)?.newWordIndex, 9)
        XCTAssertEqual(engine.processTranscript("kelime9 ikinci0", now: t0.addingTimeInterval(0.4))?.newWordIndex, 10)
    }

    func testOffTextDetectedAfterFiveSecondsAndResumesImmediately() {
        let words = [
            "bilimsel", "arastirma", "sureci", "dikkatli", "gozlem", "gerektirir",
            "veriler", "toplanir", "sonuclar", "raporlanir"
        ]
        let engine = makeEngine(words: words, startIndex: 0)
        let t0 = Date()

        XCTAssertEqual(engine.processTranscript("bilimsel arastirma", now: t0)?.newWordIndex, 1)
        _ = engine.processTranscript("arkadaslar tahtaya bakin", now: t0.addingTimeInterval(5.5))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        let resumed = engine.processTranscript("sureci dikkatli", now: t0.addingTimeInterval(6.5))
        XCTAssertEqual(resumed?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - Gerçek Dünya Gürültülü, Telaffuz Sapmalı ve TR-EN Karışık 22 Senaryo
    func testRealWorldNoisyAndMixedLanguageScenarios() {
        let pairs: [(target: String, spoken: String)] = [
            ("karakter", "garakder"),
            ("program", "pragram"),
            ("algoritma", "algortima"),
            ("fonksiyon", "funksiyon"),
            ("entegrasyon", "entegresyon"),
            ("demokrasi", "demokrati"),
            ("anayasa", "anayasaa"),
            ("paragraf", "paragrafi"),
            ("teknoloji", "teknoloci"),
            ("biyoloji", "biyolozi"),
            ("mikrofon", "mikrofun"),
            ("performans", "perfomans"),
            ("optimizasyon", "optimizasyun"),
            ("senkronizasyon", "senkronizasyun"),
            ("dokümantasyon", "dokumantasyon"),
            ("transkript", "transkrip"),
            ("veritabanı", "veritabani"),
            ("architecture", "arkitekcur"),
            ("framework", "fremwork"),
            ("benchmark", "bencmark"),
            ("streaming", "striming"),
            ("asenkron", "asenkrn")
        ]

        let docWords = pairs.flatMap { ["bu", $0.target, "kavramı"] }
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: docWords),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .maximum,
            localeIdentifier: "tr_TR"
        )

        var matchedCount = 0
        for (i, pair) in pairs.enumerated() {
            let expectedIdx = i * 3 + 1
            engine.jump(to: expectedIdx)
            if let update = engine.processTranscript(pair.spoken), update.newWordIndex == expectedIdx {
                matchedCount += 1
            }
        }
        XCTAssertGreaterThanOrEqual(
            matchedCount,
            18,
            "22 bozuk/gürültülü/TR-EN karışık kelimenin en az 18'i maksimum toleransta yakalanmalı (yakalanan: \(matchedCount))"
        )
    }

    // MARK: - Edge-Case: Çok Hızlı Konuşma, Ağır Aksan ve Uzun Sessizlik Sonrası Dönüş
    func testVeryFastSpeechBurstSkipsMultipleWordsCleanly() {
        let words = [
            "istanbul", "üniversitesi", "hukuk", "fakültesi", "anayasa", "dersinde",
            "temel", "haklar", "ve", "özgürlükler", "kapsamlı", "biçimde", "incelenmektedir"
        ]
        let engine = makeEngine(words: words, lookahead: 10)
        let u1 = engine.processTranscript("istanbul üniversitesi")
        XCTAssertEqual(u1?.newWordIndex, 1)

        // Hızlı konuşmacı aradaki birkaç kelimeyi yutarak doğrudan "anayasa dersinde" diyor
        let u2 = engine.processTranscript("istanbul üniversitesi anayasa dersinde")
        XCTAssertEqual(u2?.newWordIndex, 5)

        let u3 = engine.processTranscript("temel haklar özgürlükler kapsamlı biçimde")
        XCTAssertNotNil(u3)
        XCTAssertGreaterThanOrEqual(u3?.newWordIndex ?? 0, 10)
    }

    func testHeavyAccentAndDialectShiftTracking() {
        let words = ["öğretmen", "kitaptaki", "örnekleri", "tahtaya", "dikkatlice", "yazdı"]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(from: words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .maximum,
            localeIdentifier: "tr_TR"
        )
        let spokenSteps = ["ogretmen", "gitaptaki", "ornekleri", "dahtaya", "dikkatlije", "yazdi"]
        var progressed = 0
        for (idx, word) in spokenSteps.enumerated() {
            engine.jump(to: idx)
            if let u = engine.processTranscript(word), u.newWordIndex == idx {
                progressed += 1
            }
        }
        XCTAssertGreaterThanOrEqual(progressed, 5, "Ağır aksan/telaffuz kaymalarında en az 5/6 kelime yakalanmalı")
    }

    func testRecoveryAfterExtendedSilenceAndOffTextSpeech() {
        let words = [
            "birinci", "bölümde", "ekonomi", "tarihi", "ele", "alınmıştır",
            "ikinci", "bölümde", "sanayi", "devrimi", "etkileri", "anlatılmaktadır"
        ]
        let engine = makeEngine(words: words, lookahead: 8, wideResync: true)
        let t0 = Date()

        let startUpdate = engine.processTranscript("birinci bölümde", isFinal: true, now: t0)
        XCTAssertEqual(startUpdate?.newWordIndex, 1)

        // 45 saniye sessizlik + PDF dışı sınıf sohbeti
        let tAfterSilence = t0.addingTimeInterval(45.0)
        let offText = engine.processTranscript("arkadaşlar yarınki sınav salonu değişti", isFinal: true, now: tAfterSilence)
        XCTAssertNil(offText)
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        // Metne dönüş: konuşmacı ikinci bölümden devam ediyor
        let resumed = engine.processTranscript("ikinci bölümde sanayi devrimi", isFinal: true, now: tAfterSilence.addingTimeInterval(2.0))
        XCTAssertNotNil(resumed, "Uzun sessizlik ve PDF dışı konuşma sonrası metne dönünce takip devam etmeli")
        XCTAssertGreaterThanOrEqual(resumed?.newWordIndex ?? 0, 7)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - Hızlı O(1) Trigram Kurtarma ve Çelişki Koruması Testleri
    func testFastO1TrigramRecoveryAtTwoSecondsForwardAndBackward() {
        let words = [
            "birinci", "paragraf", "giris", "cumlesi", "burada", "basliyor",
            "aradaki", "diger", "uzun", "aciklama", "metni", "devam", "ediyor",
            "ikinci", "bolum", "hukuk", "tarihi", "incelemesi", "yapiliyor",
            "ucuncu", "bolum", "anayasa", "mahkemesi", "kararlari", "anlatiliyor"
        ]
        let engine = makeEngine(words: words, lookahead: 6, wideResync: true)
        let t0 = Date()

        // Normal başlangıç
        let u0 = engine.processTranscript("birinci paragraf", isFinal: true, now: t0)
        XCTAssertEqual(u0?.newWordIndex, 1)

        // 2.2 saniye sonra (5 sn beklemeden) ileriye atlama — partial olsa bile 3 güçlü anlamlı kelimeyle yakalar
        let tFwd = t0.addingTimeInterval(2.5)
        let fwd = engine.processTranscript("anayasa mahkemesi kararlari", isFinal: false, now: tFwd)
        XCTAssertNotNil(fwd, "2.5 saniyede ileri 3'lü O(1) trigram yakalanmalı")
        XCTAssertEqual(fwd?.newWordIndex, 23)
        XCTAssertEqual(engine.trackingState, .tracking)

        // 2.2 saniye sonra geriye dönüş (önceki bölüme geri okuma)
        let tBack = tFwd.addingTimeInterval(2.5)
        let back = engine.processTranscript("hukuk tarihi incelemesi", isFinal: false, now: tBack)
        XCTAssertNotNil(back, "2.5 saniyede geri 3'lü O(1) trigram yakalanmalı")
        XCTAssertEqual(back?.newWordIndex, 17)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    func testFastTrigramRejectsStopWordsOnPartialWithoutOffText() {
        let words = [
            "baslangic", "kelimesi", "ile", "okuma", "devam", "ediyor",
            "ve", "bir", "de", "diger", "konular", "var", "burada", "cok", "uzun", "metin"
        ]
        let engine = makeEngine(words: words, lookahead: 4, wideResync: true)
        let t0 = Date()
        _ = engine.processTranscript("baslangic kelimesi", isFinal: true, now: t0)

        // Stop-word ağırlıklı 3 kelimelik partial sıçrama yapmamalı ve offText tetiklememeli
        let badPartial = engine.processTranscript("ve bir de", isFinal: false, now: t0.addingTimeInterval(2.5))
        XCTAssertNil(badPartial)
        XCTAssertEqual(engine.trackingState, .tracking)
    }
}
