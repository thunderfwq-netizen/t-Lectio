import XCTest
@testable import PDFTakip

final class AudioAndPiPTests: XCTestCase {

    // MARK: - 1. SpeechPipelineCoordinator Durum ve Hata Yolları
    @MainActor
    func testSpeechPipelineCoordinatorStopResetsState() {
        let coordinator = SpeechPipelineCoordinator()
        var lastListeningState: Bool?
        var lastAudioLevel: Float?
        var lastStatus: String?

        coordinator.onListeningStateChanged = { lastListeningState = $0 }
        coordinator.onAudioLevel = { lastAudioLevel = $0 }
        coordinator.onStatusChange = { lastStatus = $0 }

        coordinator.updateContextualHints(["kitap", "edebiyat"])
        coordinator.stop(keepSessionForPiP: false)

        XCTAssertFalse(coordinator.isListening)
        XCTAssertEqual(lastListeningState, false)
        XCTAssertEqual(lastAudioLevel, 0.0)
        XCTAssertEqual(lastStatus, "Dinleme duraklatıldı")
    }

    // MARK: - 2. PiPMiniCardManager Başlangıç ve Yeniden Çizim
    func testPiPMiniCardManagerInitialStateAndFrameUpdate() {
        let pip = PiPMiniCardManager()
        XCTAssertFalse(pip.isPiPActive)

        pip.updateCard(
            previousWords: "birinci ikinci",
            activeWord: "üçüncü",
            nextWords: "dördüncü beşinci",
            pageInfo: "Sayfa 1 / 10",
            progress: 0.25,
            wpm: 140,
            isListening: true,
            highlightColor: .systemYellow,
            cardTheme: .dark
        )
        pip.forceRedrawLastFrame()
        pip.invalidatePlaybackState()
        XCTAssertFalse(pip.isPiPActive)
    }

    // MARK: - 3. DeepgramWebSocketService Güvenli URL ve Hata Lokalizasyonu
    func testDeepgramSafeURLAndLocalizedErrorMessages() {
        let url = DeepgramWebSocketService.buildListenURL(
            model: .nova3,
            language: .turkish,
            keyterms: ["roman", "hikaye"]
        )
        XCTAssertNotNil(url)
        XCTAssertEqual(url?.scheme, "wss")
        XCTAssertEqual(url?.host, "api.eu.deepgram.com")
        XCTAssertEqual(DeepgramWebSocketService.prewarmURL?.host, "api.eu.deepgram.com")
        XCTAssertEqual(DeepgramWebSocketService.batchThresholdBytes, 1_280)
        XCTAssertGreaterThanOrEqual(DeepgramWebSocketService.maxPreRollBytes, 32_000)
        XCTAssertTrue(url?.query?.contains("keyterm=roman") == true)

        let authMsg = DeepgramWebSocketService.localizedErrorMessage(code: 401, fallback: "err")
        XCTAssertTrue(authMsg.contains("API anahtarı"))

        let quotaMsg = DeepgramWebSocketService.localizedErrorMessage(code: 429, fallback: "err")
        XCTAssertTrue(quotaMsg.contains("429"))

        let netMsg = DeepgramWebSocketService.localizedErrorMessage(code: NSURLErrorNotConnectedToInternet, fallback: "err")
        XCTAssertTrue(netMsg.contains("İnternet"))
    }

    // MARK: - 4. WordMatcherEngine resetTranscriptBuffer() unmatchedStreak Sıfırlaması
    func testResetTranscriptBufferClearsBufferAndStreak() {
        let engine = WordMatcherEngine()
        let words = ["bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz"]
        let tokens = words.enumerated().map { idx, w in
            WordToken(
                id: idx, index: idx, pageIndex: 0,
                rawText: w, normalizedText: TextNormalizer.normalizeWord(w),
                bounds: .zero, sentenceIndex: -1
            )
        }
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 8, localeIdentifier: "tr_TR")

        // Eşleşmeyen kelimelerle unmatchedStreak yükselt
        _ = engine.processTranscript("alakasız kelime")
        _ = engine.processTranscript("başka alakasız")
        engine.resetTranscriptBuffer()

        // Aynı transcript tekrar gönderilebilmeli ve normal eşleşme çalışmalı
        let update = engine.processTranscript("bir iki")
        XCTAssertNotNil(update)
    }

    // MARK: - 5. Büyük PDF Sayfa Penceresi ve Manuel OCR Metni Ekleme
    func testLargeDocumentPageWindowAndManualOCRPageInsertion() {
        var tokens: [WordToken] = []
        for page in 0..<120 {
            let tok = WordToken(
                id: page, index: page, pageIndex: page,
                rawText: "kelime\(page)", normalizedText: "kelime\(page)",
                bounds: .zero, sentenceIndex: -1
            )
            tokens.append(tok)
        }
        let doc = ExtractedPDFDocument(
            documentID: "large-doc",
            fileName: "mega.pdf",
            localURL: URL(fileURLWithPath: "/tmp/mega.pdf"),
            pageCount: 120,
            tokens: tokens,
            failedOCRPages: [15]
        )

        XCTAssertTrue(doc.isLargeDocument)
        let windowTokens = doc.tokens(inPageWindowAround: 50, radius: 2)
        XCTAssertEqual(windowTokens.count, 5)
        XCTAssertEqual(windowTokens.first?.pageIndex, 48)
        XCTAssertEqual(windowTokens.last?.pageIndex, 52)

        let updated = doc.addingManualText("manuel okunan metin", forPageIndex: 15, localeIdentifier: "tr_TR")
        XCTAssertTrue(updated.failedOCRPages.isEmpty)
        XCTAssertEqual(updated.tokens.count, doc.tokens.count - 1 + 3)
    }

    // MARK: - 6. Şeffaf Zorluk Formülü ve Demo Modu Etiketi
    func testDifficultyBreakdownAndDemoModeFlag() {
        let metric = WordBehaviorMetric(
            id: "melankoli",
            displayWord: "melankoli",
            documentID: "doc1",
            pageNumber: 3,
            wordIndex: 12,
            skipCount: 2,
            lowConfidenceCount: 1,
            lookupCount: 1
        )
        XCTAssertEqual(metric.difficultyScore, 12)
        XCTAssertTrue(metric.difficultyBreakdown.contains("= 12"))
        XCTAssertTrue(ReadingSimulatorService.isDemoMode)
    }

    // MARK: - 7. PiP Uzun Kelime Ölçekleme, Akıllı Kontrast ve Çoklu Düzen
    func testPiPFittedFontSizeAndSmartContrastAndLayouts() {
        let shortSize = PiPMiniCardManager.fittedFontSize(
            for: "kitap",
            maxWidth: 480,
            maxFontSize: 40,
            minFontSize: 22
        )
        let longSize = PiPMiniCardManager.fittedFontSize(
            for: "karşılaştırılamayacaklarından",
            maxWidth: 320,
            maxFontSize: 40,
            minFontSize: 22
        )
        XCTAssertEqual(shortSize, 40)
        XCTAssertLessThan(longSize, shortSize)
        XCTAssertGreaterThanOrEqual(longSize, 22)

        XCTAssertEqual(PiPMiniCardManager.contrastingTextColor(for: UIColor.systemYellow), UIColor.black)
        XCTAssertEqual(PiPMiniCardManager.contrastingTextColor(for: UIColor(red: 0.08, green: 0.12, blue: 0.45, alpha: 1.0)), UIColor.white)

        let manager = PiPMiniCardManager()
        for mode in PiPLayoutMode.allCases {
            manager.updateCard(
                previousWords: "önceki metin",
                activeWord: "karşılaştırılamayacak",
                nextWords: "sonraki kelimeler burada devam eder",
                pageInfo: "2 / 10",
                progress: 0.35,
                wpm: 145,
                isListening: true,
                highlightColor: UIColor.systemBlue,
                cardTheme: .dark,
                layoutMode: mode
            )
        }
        manager.recoverDisplayLayerAndRedraw()
    }

    // MARK: - 8. İsim / Tetik Kelime Uyarısı ve PiP Dikkat Çerçevesi
    @MainActor
    func testTriggerKeywordMatchingAndPiPAlertRender() {
        var settings = AppSettings()
        settings.triggerKeywordsRaw = "Ahmet, devam et, sıradaki"
        let keywords = settings.parsedTriggerKeywords
        XCTAssertEqual(keywords.count, 3)

        let matchedName = ReaderViewModel.findTriggeredKeyword(
            in: "şimdi buradan ahmet okusun",
            keywords: keywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(matchedName, "ahmet")

        let matchedPhrase = ReaderViewModel.findTriggeredKeyword(
            in: "lütfen kaldığımız yerden devam et",
            keywords: keywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertEqual(matchedPhrase, "devam et")

        let noMatch = ReaderViewModel.findTriggeredKeyword(
            in: "kitabın dördüncü bölümü başlıyor",
            keywords: keywords,
            localeIdentifier: "tr_TR"
        )
        XCTAssertNil(noMatch)

        let manager = PiPMiniCardManager()
        manager.updateCard(
            previousWords: "önceki",
            activeWord: "kelime",
            nextWords: "devam ediyor",
            pageInfo: "4 / 20",
            progress: 0.2,
            wpm: 140,
            isListening: true,
            highlightColor: .systemYellow,
            cardTheme: .dark,
            layoutMode: .teleprompter,
            alertBannerText: "SIRA SENDE"
        )
    }

    // MARK: - 9. Gemini Akıllı Sıra Algılama JSON Çözümleyici ve Sınıf İpucu
    @MainActor
    func testGeminiTurnTriggerParserAndClassroomCalloutCue() {
        let positive = AIWordMeaningService.parseTurnTriggerResponse(#"```json\n{"triggered": true, "reason": "Öğretmen adını söyledi"}\n```"#)
        XCTAssertEqual(positive?.triggered, true)
        XCTAssertEqual(positive?.reason, "Öğretmen adını söyledi")

        let negative = AIWordMeaningService.parseTurnTriggerResponse(#"{"triggered": false, "reason": "Kitapta geçen isim"}"#)
        XCTAssertEqual(negative?.triggered, false)

        XCTAssertTrue(ReaderViewModel.containsClassroomCalloutCue(in: "şimdi sıradaki arkadaş devam etsin", localeIdentifier: "tr_TR"))
        XCTAssertFalse(ReaderViewModel.containsClassroomCalloutCue(in: "yağmur pencere camına vuruyordu", localeIdentifier: "tr_TR"))
    }

    // MARK: - Bildirim Dönüşü ve PiP Kapatma Güvenliği
    @MainActor
    func testStopPiPAndNotificationReturnHandlerAreSafe() {
        let pip = PiPMiniCardManager()
        pip.stopPiP()
        XCTAssertFalse(pip.isPiPActive)

        let vm = ReaderViewModel()
        vm.handleNotificationReturnToApp()
        XCTAssertFalse(vm.isPiPActive)
        XCTAssertEqual(TurnAlertNotificationDelegate.turnAlertCategoryID, "TLECTIO_TURN_ALERT")
    }

    // MARK: - iOS 26+ SpeechAnalyzer Yaşam Döngüsü ve Geri Dönüş (Fallback) Sözleşmesi
    func testSpeechAnalyzerServiceLifecycleAndFallbackContract() async {
        let analyzer = SpeechAnalyzerService()
        analyzer.stop()

        #if !compiler(>=6.2)
        let started = await analyzer.startIfSupported(
            language: .turkish,
            onTranscript: { _, _ in },
            onStatusChange: { _ in }
        )
        XCTAssertFalse(started, "Xcode 26 / Swift 6.2 öncesi SDK'da güvenli şekilde klasik SFSpeechRecognizer'a düşmeli")
        #else
        if #unavailable(iOS 26.0) {
            let started = await analyzer.startIfSupported(
                language: .turkish,
                onTranscript: { _, _ in },
                onStatusChange: { _ in }
            )
            XCTAssertFalse(started, "iOS 26 öncesi sistemlerde güvenli şekilde klasik SFSpeechRecognizer'a düşmeli")
        }
        #endif

        analyzer.stop()
    }
}
