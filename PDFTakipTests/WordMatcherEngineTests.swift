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

    func testRepeatedWordHayatNeverLeapsOverMidWindowOccurrence() {
        let words = [
            "once", "kisa", "bir", "not", "var", "hayat", "burada",
            "sonra", "baska", "bir", "not", "var", "once", "hayat", "devam"
        ]
        let tokens = words.enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 14, localeIdentifier: "tr_TR")

        // "once" okunduktan sonra "hayat" dendiginde index 13'teki "once hayat" bigramina degil,
        // onceki kelimeden sonraki ilk "hayat"a (index 5) gitmeli
        _ = engine.processTranscript("once")
        let update = engine.processTranscript("once hayat")
        XCTAssertEqual(update?.newWordIndex, 5)
    }

    func testVolatilePartialNeverTriggersWideResyncOrDoubleAdvanceOnTailRevision() {
        let words = [
            "bir", "hayat", "hikayesi", "okurken", "yeni", "hayat", "baslar"
        ]
        let engine = makeEngine(words: words, startIndex: 0)

        // Ilk "bir hayat" partial olarak ilerler -> index 1
        let u1 = engine.processTranscript("bi hayat", isFinal: false)
        XCTAssertEqual(u1?.newWordIndex, 1)

        // Apple Speech onceki kelimeyi "bi" -> "bir" diye revize edip kuyrukta ayni "hayat"i tekrar yollarsa
        // index 5'teki ikinci "hayat"a sicramamali!
        let uRev = engine.processTranscript("bir hayat", isFinal: false)
        XCTAssertNil(uRev, "Kumulatif STT revizyonu ayni kuyruk kelimesiyle ikinci kez sicramamali")
    }

    func testRepeatedWordNeverJumpsBackwardIntoConsumedText() {
        let words = [
            "guzel", "hayat", "baslar", "sabah", "gunes", "dogar", "kuslar", "ucar",
            "insan", "calisir", "zaman", "gecer", "aksam", "olur", "yeni", "hayat", "gelir"
        ]
        let engine = makeEngine(words: words, startIndex: 0)

        // Ilk 10 kelime okunur (index 1'deki "hayat" okunup gecilir)
        var spoken = ""
        for i in 0..<10 {
            spoken = spoken.isEmpty ? words[i] : "\(spoken) \(words[i])"
            _ = engine.processTranscript(spoken)
        }

        // 5 saniye sonra tekrar "guzel hayat" gibi 2 kelimelik tekrar/yanki gelirse ASLA index 1'e geri sicramamali
        let later = Date().addingTimeInterval(5.0)
        let backwardAttempt = engine.processTranscript("guzel hayat", isFinal: true, now: later)
        if let res = backwardAttempt {
            XCTAssertGreaterThanOrEqual(res.newWordIndex, 10, "Tekrarli kelime okunmus onceki konuma geri sicramamali")
        }
    }

    func testPageBoundaryBlocksMidPageCrossPageJumpAndAllowsNaturalPageTurn() {
        // Sayfa 0: 40 kelime, Sayfa 1: 20 kelime, Sayfa 2: 20 kelime
        var tokens: [WordToken] = []
        let p0Words = (0..<40).map { "kelime\($0)" }
        let p1Words = ["ozel", "paragraf", "baslangici"] + (3..<20).map { "ikinci\($0)" }
        let p2Words = ["ucuncu", "sayfa", "metni"] + (3..<20).map { "uc\($0)" }

        var idx = 0
        for w in p0Words {
            tokens.append(WordToken(id: idx, index: idx, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0))
            idx += 1
        }
        for w in p1Words {
            tokens.append(WordToken(id: idx, index: idx, pageIndex: 1, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 1))
            idx += 1
        }
        for w in p2Words {
            tokens.append(WordToken(id: idx, index: idx, pageIndex: 2, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 2))
            idx += 1
        }

        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")

        // Sayfa 0'in basindayken Sayfa 1'deki 2 kelimelik bigram ile sayfa atlamamali
        let t0 = Date()
        _ = engine.processTranscript("kelime0", now: t0)
        let midPageJump = engine.processTranscript("ozel paragraf", now: t0.addingTimeInterval(5.0))
        XCTAssertNil(midPageJump, "Sayfa ortasindan 2 kelimeyle sonraki sayfaya sicramamali")

        // Sayfa 0'in basindayken Sayfa 2'deki 3 kelimelik trigram ile 2 sayfa otesine hic sicramamali
        let twoPageJump = engine.processTranscript("ucuncu sayfa metni", now: t0.addingTimeInterval(6.0))
        XCTAssertNil(twoPageJump, "Otomatik STT 2 sayfa otesine sicramamali")

        // Sayfa 0'in sonuna gelindiginde Sayfa 1'e gecis sifir gecikmeyle calismali
        engine.jump(to: 39)
        let lastWordP0 = engine.processTranscript("kelime39", now: t0.addingTimeInterval(7.0))
        XCTAssertEqual(lastWordP0?.newWordIndex, 39)
        let firstWordP1 = engine.processTranscript("kelime39 ozel", now: t0.addingTimeInterval(7.4))
        XCTAssertEqual(firstWordP1?.newWordIndex, 40, "Dogal sayfa sonu gecisi aninda sonraki sayfaya gecmeli")
    }

    func testOffTextSpeechHysteresisIgnoresPauseAndStrayWordThenResumesOnBigram() {
        let words = [
            "bilimsel", "arastirma", "sureci", "dikkatli", "gozlem", "gerektirir",
            "veriler", "toplanir", "sonuclar", "raporlanir"
        ]
        let engine = makeEngine(words: words, startIndex: 0)
        let t0 = Date()

        let u0 = engine.processTranscript("bilimsel arastirma", now: t0)
        XCTAssertEqual(u0?.newWordIndex, 1)

        // 5 saniyelik sessiz duraklamanin ardindan tek bir dolgu sozcuk PDF disi konusma sayilmamali
        _ = engine.processTranscript("eee", now: t0.addingTimeInterval(5.0))
        XCTAssertEqual(engine.trackingState, .tracking)

        // 3 ardisik anlamli PDF disi ifade 4+ saniye sonra kararli sekilde offTextSpeech'e gecmeli
        _ = engine.processTranscript("arkadaslar tahtaya bakin", now: t0.addingTimeInterval(5.5))
        _ = engine.processTranscript("sinav haftasi yaklasiyor", now: t0.addingTimeInterval(7.0))
        _ = engine.processTranscript("odevlerinizi yarin getirin", now: t0.addingTimeInterval(8.6))
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        // PDF disi moddayken uzaktaki tek bir kelimeyle yanlislikla metne donmemeli
        let stray = engine.processTranscript("raporlanir", now: t0.addingTimeInterval(9.2))
        XCTAssertNil(stray)
        XCTAssertEqual(engine.trackingState, .offTextSpeech)

        // Metindeki gercek 2 kelimelik bigram okundugunda aninda devam etmeli
        let resumed = engine.processTranscript("sureci dikkatli", now: t0.addingTimeInterval(9.8))
        XCTAssertEqual(resumed?.newWordIndex, 3)
        XCTAssertEqual(engine.trackingState, .tracking)
    }
}
