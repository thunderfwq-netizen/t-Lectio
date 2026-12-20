import XCTest
import Vision
@testable import PDFTakip

/// Ekstrem++ / Ekstrem+++ / Ekstrem+++++ kırılma noktalarını ve
/// Kolay → Orta, Orta → Zor, Zor → Ekstrem geçiş senaryolarını doğrulayan test paketi.
final class EkstremAndTransitionTests: XCTestCase {

    private func makeTokens(_ words: [String], locale: String = "tr_TR") -> [WordToken] {
        words.enumerated().map { idx, raw in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: idx / 60,
                rawText: raw,
                normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: locale),
                bounds: .zero,
                sentenceIndex: idx / 12
            )
        }
    }

    // MARK: - Ekstrem++ / Ekstrem+++ / Ekstrem+++++ Kırılma Senaryoları

    /// Ekstrem++: Yankılı amfide çoklu konuşmacı paraziti (off-text gürültü) imleci yanlış yere sıçratmamalı;
    /// asıl okuyucu metne döndüğünde takip kaldığı yerden güvenle devam etmeli.
    func testEkstremPlusPlusMultiSpeakerInterferenceProtectsCursor() {
        let words = [
            "istanbul", "bogazi", "sabah", "sisinde", "sessizce", "uzanirken",
            "vapurlar", "iskelenden", "ayrilip", "karsi", "kiyilara", "dogru",
            "ilerliyordu", "martilar", "gokyuzunde", "daireler", "cizerek", "ucuyordu"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let first = engine.processTranscript("istanbul bogazi sabah sisinde", isFinal: true, source: .deepgram)
        XCTAssertEqual(first?.newWordIndex, 3)

        // İkinci konuşmacıdan tamamen metin dışı 3 ardışık parazit cümlesi
        XCTAssertNil(engine.processTranscript("hocam pencereyi acabilir miyiz cok sicak oldu", isFinal: true, source: .deepgram))
        XCTAssertNil(engine.processTranscript("arkadaki sira biraz sessiz olun lutfen", isFinal: true, source: .deepgram))
        XCTAssertNil(engine.processTranscript("kalemimi dusurdum hemen aliyorum", isFinal: true, source: .deepgram))

        // Asıl okuyucu kaldığı yerden devam ettiğinde imleç güvenle ilerlemeli
        let resumed = engine.processTranscript("sessizce uzanirken vapurlar iskelenden", isFinal: true, source: .deepgram)
        XCTAssertNotNil(resumed, "Çoklu konuşmacı gürültüsü sonrası asıl okuyucu tekrar yakalanmalı")
        XCTAssertGreaterThanOrEqual(resumed?.newWordIndex ?? -1, 6)
    }

    /// Ekstrem+++: Termal baskı ve Düşük Güç Modunda VisionOCRService çözünürlüğü ve tanıma seviyesini uyarlamalı.
    func testEkstremPlusPlusPlusAdaptiveOCRConfigScalesUnderThermalAndLowPower() {
        let nominal = VisionOCRService.adaptiveConfig(thermalState: .nominal, isLowPowerMode: false)
        XCTAssertEqual(nominal.maxDimension, 2000.0)
        XCTAssertEqual(nominal.baseScale, 2.0)
        XCTAssertEqual(nominal.recognitionLevel, .accurate)

        let lowPower = VisionOCRService.adaptiveConfig(thermalState: .nominal, isLowPowerMode: true)
        XCTAssertLessThan(lowPower.maxDimension, nominal.maxDimension)
        XCTAssertEqual(lowPower.recognitionLevel, .accurate)

        let fair = VisionOCRService.adaptiveConfig(thermalState: .fair, isLowPowerMode: false)
        XCTAssertLessThan(fair.maxDimension, nominal.maxDimension)

        let serious = VisionOCRService.adaptiveConfig(thermalState: .serious, isLowPowerMode: false)
        XCTAssertEqual(serious.maxDimension, 1280.0)
        XCTAssertEqual(serious.recognitionLevel, .fast)

        let critical = VisionOCRService.adaptiveConfig(thermalState: .critical, isLowPowerMode: true)
        XCTAssertEqual(critical.maxDimension, 1280.0)
        XCTAssertEqual(critical.recognitionLevel, .fast)

        // Dil listesi tekrarsız olmalı
        let langs = VisionOCRService.normalizedRecognitionLanguages(for: "tr_TR")
        XCTAssertEqual(langs, ["tr-TR", "en-US"])
    }

    /// Ekstrem+++: Kötü taranmış OCR karakter bozulmalarında Maksimum Destek toleransı takibi sürdürebilmeli.
    func testEkstremPlusPlusPlusMaximumSupportToleranceHandlesNoisyOCRTokens() {
        // Kötü taranmış PDF'ten gelen bozuk OCR kelimeleri (ör. e->c, i->l, r->n kaymaları)
        let noisyOCRWords = [
            "cumhuriyct", "doneminde", "edebiyati", "gelistiren",
            "yazarlar", "toplumsal", "gercekligi", "anlatmistir"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(noisyOCRWords),
            startIndex: 0,
            lookaheadWindow: 10,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .maximum,
            toleranceTuning: .maximumSupport,
            localeIdentifier: "tr_TR"
        )

        let u1 = engine.processTranscript("cumhuriyet doneminde edebiyati gelistiren", isFinal: true, source: .deepgram)
        XCTAssertNotNil(u1, "Maksimum Destek OCR harf kaymalarında eşleşmeyi korumalı")
        XCTAssertGreaterThanOrEqual(u1?.newWordIndex ?? -1, 2)

        let u2 = engine.processTranscript("yazarlar toplumsal gercekligi anlatmistir", isFinal: true, source: .deepgram)
        XCTAssertNotNil(u2)
        XCTAssertEqual(u2?.newWordIndex, 7)
    }

    /// Ekstrem+++++: Eşzamanlı kaos — 500 kelimelik belge + ses kesintisi + önbellek temizliği +
    /// metin dışı gürültü + toparlanma döngüsünde çökme veya sınır dışı indeks olmamalı.
    func testEkstremFivePlusSimultaneousChaosNeverCrashesOrJumpsUnsafely() {
        var words = (0..<500).map { "kelime\($0)" }
        // Uzak test kelimesi kelime4 ile aynı öneki paylaşmamalı (yoksa "kelime490" -> "kelime4" %80 önek benzerliği verir)
        words[490] = "sonparagrafa"
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(words),
            startIndex: 0,
            lookaheadWindow: 10,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let start = engine.processTranscript("kelime0 kelime1 kelime2 kelime3", isFinal: true, source: .deepgram)
        XCTAssertEqual(start?.newWordIndex, 3)

        // Kaos patlaması: ses kesintisi + bellek baskısı önbellek temizliği + alakasız gürültü
        engine.notifyAudioDiscontinuity()
        engine.trimTransientCaches()
        XCTAssertEqual(engine.trackingState, .recoveringFromStall)

        for noise in ["alo sesim geliyor mu", "telefon caliyor kapat", "sonparagrafa"] {
            let result = engine.processTranscript(noise, isFinal: true, source: .deepgram)
            XCTAssertNil(result, "Kaos anında tek uzak kelime veya gürültü imleci sıçratmamalı: \(noise)")
        }

        // Kesinti bittikten sonra kaldığı yerden devam
        let recovered = engine.processTranscript("kelime4 kelime5 kelime6", isFinal: true, source: .deepgram)
        XCTAssertNotNil(recovered)
        XCTAssertEqual(recovered?.newWordIndex, 6)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - Geçiş Senaryoları (Kolay → Orta, Orta → Zor, Zor → Ekstrem)

    /// 🟣 Kolay → Orta: Sakin bireysel okumadan sınıf içi hızlı ve kelime atlamalı okumaya geçiş.
    func testTransitionKolayToOrtaAccelerationAndToleranceUpgrade() {
        let words = [
            "birinci", "bolumde", "temel", "kavramlar", "aciklanir",
            "ikinci", "bolumde", "ornek", "uygulamalar", "detayli", "incelenir",
            "ucuncu", "bolumde", "sonuclar", "ozetlenir"
        ]
        let engine = WordMatcherEngine()
        // Başlangıç: Kolay (standart tolerans, bireysel mod)
        engine.configure(
            tokens: makeTokens(words),
            startIndex: 0,
            lookaheadWindow: 6,
            classroomMode: false,
            wideResyncEnabled: false,
            speechTolerance: .standard,
            localeIdentifier: "tr_TR"
        )

        let kolay = engine.processTranscript("birinci bolumde temel kavramlar", isFinal: true, source: .deepgram)
        XCTAssertEqual(kolay?.newWordIndex, 3)

        // Geçiş: Orta (sınıf modu + uyarlanabilir tolerans + daha geniş pencere)
        engine.updateOptions(
            lookahead: 10,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            toleranceTuning: .balanced
        )

        // Hızlı okumada "aciklanir" ve "ornek" atlanıyor
        let orta = engine.processTranscript("ikinci bolumde uygulamalar detayli incelenir", isFinal: true, source: .deepgram)
        XCTAssertNotNil(orta, "Kolay → Orta geçişinde canlı ayar değişimi takibi bozmamalı")
        XCTAssertEqual(orta?.newWordIndex, 10)
    }

    /// 🟣 Orta → Zor: Akıcı okumadan peltek/bozuk telaffuz ve duraksamalı okumaya geçiş.
    func testTransitionOrtaToZorDisfluencyAndPhoneticDrift() {
        let words = [
            "bilimsel", "arastirmalar", "tarihsel", "belgelerle", "desteklenerek",
            "gelecek", "nesillere", "aktarilir", "kulturel", "miras", "korunur"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(words),
            startIndex: 0,
            lookaheadWindow: 8,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        let orta = engine.processTranscript("bilimsel arastirmalar tarihsel", isFinal: true, source: .deepgram)
        XCTAssertEqual(orta?.newWordIndex, 2)

        // Zor: dolgu sesler + bozuk telaffuz (belgelerle -> belgelele, desteklenerek -> destelenerek)
        let zor = engine.processTranscript("eee seyy belgelele destelenerek gelecek nesillere aktarilir", isFinal: true, source: .deepgram)
        XCTAssertNotNil(zor, "Orta → Zor geçişinde telaffuz sapmaları ve dolgu kelimeler tolere edilmeli")
        XCTAssertGreaterThanOrEqual(zor?.newWordIndex ?? -1, 6)
    }

    /// 🟣 Zor → Ekstrem: Aktif gürültülü takipten ağ/ses kopması + önbellek temizliği + tekrar kilitlenme geçişi.
    func testTransitionZorToEkstremDiscontinuityAndSafeRecovery() {
        let words = [
            "ekonomik", "kalkinma", "stratejileri", "uzun", "vadeli", "planlama",
            "gerektirir", "enerji", "verimliligi", "ve", "surdurulebilir", "uretim",
            "modelleri", "modern", "sanayinin", "temelini", "olusturur"
        ]
        let engine = WordMatcherEngine()
        engine.configure(
            tokens: makeTokens(words),
            startIndex: 0,
            lookaheadWindow: 10,
            classroomMode: true,
            wideResyncEnabled: true,
            speechTolerance: .articulatory,
            localeIdentifier: "tr_TR"
        )

        // Zor aşaması: hızlı ve ara kelimeli takip
        let zor = engine.processTranscript("ekonomik kalkinma stratejileri uzun vadeli", isFinal: true, source: .deepgram)
        XCTAssertEqual(zor?.newWordIndex, 4)

        // Ekstrem geçişi: ağ kopması + ses kesintisi + sınıf içi metin dışı konuşma
        engine.notifyAudioDiscontinuity()
        XCTAssertEqual(engine.trackingState, .recoveringFromStall)
        XCTAssertNil(engine.processTranscript("internet gitti mi baglanti koptu galiba", isFinal: true, source: .deepgram))

        // Bağlantı dönünce okuyucu 2+ ayırt edici kelimeyle devam ediyor
        let ekstremRecovery = engine.processTranscript("planlama gerektirir enerji verimliligi", isFinal: true, source: .deepgram)
        XCTAssertNotNil(ekstremRecovery, "Zor → Ekstrem kesintisi sonrası doğru metin geldiğinde takip yeniden kilitlenmeli")
        XCTAssertEqual(ekstremRecovery?.newWordIndex, 8)
        XCTAssertEqual(engine.trackingState, .tracking)
    }

    // MARK: - Çekirdek Dışı Performans Katmanı Testleri (PDF Overlay & Enerji)

    /// PDFPageOverlayViewProvider koordinat dönüşümü sol-alt PDF uzayını sol-üst UIView uzayına hatasız çevirmeli.
    func testPDFOverlayCoordinateMappingFlipsYAxisAndHandlesCropBoxOffset() {
        let pageBox = CGRect(x: 10, y: 20, width: 600, height: 800)
        let overlayBounds = CGRect(x: 0, y: 0, width: 300, height: 400) // 0.5x ölçek
        let wordRect = CGRect(x: 110, y: 720, width: 80, height: 20)

        let mapped = WordHighlightOverlayView.mapPageRectToOverlayBounds(
            pageRect: wordRect,
            pageBox: pageBox,
            overlayBounds: overlayBounds
        )
        XCTAssertNotNil(mapped)
        XCTAssertEqual(mapped?.origin.x ?? -1, 50.0, accuracy: 0.01)
        XCTAssertEqual(mapped?.origin.y ?? -1, 40.0, accuracy: 0.01)
        XCTAssertEqual(mapped?.width ?? -1, 40.0, accuracy: 0.01)
        XCTAssertEqual(mapped?.height ?? -1, 10.0, accuracy: 0.01)
    }

    /// LiveDiagnosticsMonitor düşük güç ve ısınma durumunda CADisplayLink kare hızını 30 Hz'e indirmeli.
    func testLiveDiagnosticsFrameRateRangeScalesDownForBatteryAndThermal() {
        let normal = LiveDiagnosticsMonitor.recommendedFrameRateRange(isLowPowerMode: false, thermalState: .nominal)
        XCTAssertEqual(normal.preferred, 60)
        XCTAssertEqual(normal.maximum, 60)

        let lowPower = LiveDiagnosticsMonitor.recommendedFrameRateRange(isLowPowerMode: true, thermalState: .nominal)
        XCTAssertEqual(lowPower.preferred, 30)
        XCTAssertEqual(lowPower.maximum, 30)

        let hot = LiveDiagnosticsMonitor.recommendedFrameRateRange(isLowPowerMode: false, thermalState: .serious)
        XCTAssertEqual(hot.preferred, 30)
        XCTAssertEqual(hot.maximum, 30)
    }

    /// Büyük normal PDF'ler (40+ sayfa veya 5.000+ kelime) ve tüm OCR PDF'leri disk önbelleğine alınmalı;
    /// küçük normal PDF'ler gereksiz disk yazımı yapmamalı.
    func testLargeNormalPDFDiskCacheThreshold() {
        XCTAssertTrue(PDFExtractor.shouldCacheExtractedDocument(usedOCR: true, pageCount: 2, tokenCount: 150))
        XCTAssertTrue(PDFExtractor.shouldCacheExtractedDocument(usedOCR: false, pageCount: 316, tokenCount: 99_471))
        XCTAssertTrue(PDFExtractor.shouldCacheExtractedDocument(usedOCR: false, pageCount: 12, tokenCount: 5_200))
        XCTAssertFalse(PDFExtractor.shouldCacheExtractedDocument(usedOCR: false, pageCount: 10, tokenCount: 1_800))
    }

    // MARK: - PDF Dışı & Türkçe Uyarı Tetik Sistemi Testleri

    /// Diyakritik düşmesi (Ömer->omer), 1 harf STT hatası (Yusuf->yusif), ünsüz yumuşaması (Burak->burağa)
    /// ve bölünmüş isimler (Göktuğ->gök tuğ) PDF dışı konuşmada güvenle yakalanmalı.
    @MainActor
    func testTurnAlertTriggerHandlesTurkishDiacriticsSofteningAndSplitNames() {
        XCTAssertEqual(
            ReaderViewModel.findTriggeredKeyword(in: "tamam omer sen oku", keywords: ["ömer"], localeIdentifier: "tr_TR"),
            "ömer"
        )
        XCTAssertEqual(
            ReaderViewModel.findTriggeredKeyword(in: "hadi yusif devam et", keywords: ["yusuf"], localeIdentifier: "tr_TR"),
            "yusuf"
        )
        XCTAssertEqual(
            ReaderViewModel.findTriggeredKeyword(in: "sira buraga geldi", keywords: ["burak"], localeIdentifier: "tr_TR"),
            "burak"
        )
        XCTAssertEqual(
            ReaderViewModel.findTriggeredKeyword(in: "simdi gok tug okusun", keywords: ["göktuğ"], localeIdentifier: "tr_TR"),
            "göktuğ"
        )
    }

    /// Deepgram'ın ardışık kısa parçalarına bölünen çok kelimeli tetikler (örn. "tamam ahmet" + "oku bakalım")
    /// kayan tampon sayesinde PDF dışı konuşmada kesintisiz yakalanmalı.
    @MainActor
    func testTurnAlertRollingBufferCatchesCrossChunkMultiWordTrigger() {
        let vm = ReaderViewModel()
        vm.settings.speechLanguage = .turkish
        vm.resetTriggerRollingBuffer()

        let now = Date()
        _ = vm.appendToTriggerRollingBuffer(transcript: "tamam ahmet", now: now)
        let combined = vm.appendToTriggerRollingBuffer(transcript: "oku bakalım", now: now.addingTimeInterval(0.3))

        let matched = ReaderViewModel.findTriggeredKeyword(
            in: combined,
            keywords: ["ahmet oku"],
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(matched, "ahmet oku")
    }
}
