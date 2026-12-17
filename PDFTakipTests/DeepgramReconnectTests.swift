import XCTest
@testable import PDFTakip

final class DeepgramReconnectTests: XCTestCase {

    // MARK: - 1. Yetkilendirme / Kredi Hatalarında Yeniden Bağlanma Yapılmaz (Anında Durdur)
    func testFatalAuthErrorsAbortImmediatelyWithoutReconnect() {
        let fatalCodes = [-1011, 401, 403]
        for code in fatalCodes {
            let decision = DeepgramWebSocketService.evaluateReconnectDecision(
                errorCode: code,
                fallbackDescription: "auth error",
                isNetworkReachable: true,
                currentAttempts: 0
            )
            switch decision {
            case .fatalAuthError(let message):
                XCTAssertFalse(message.isEmpty, "Hata kodu \(code) için kullanıcı mesajı boş olmamalı")
            default:
                XCTFail("Hata kodu \(code) fatalAuthError döndürmeli, gelen: \(decision)")
            }
        }
    }

    // MARK: - 2. Çevrimiçi Ağ Kopmasında Üstel Geri Çekilme (Exponential Backoff)
    func testOnlineNetworkDropFollowsBackoffScheduleAndExhaustsAfterFiveAttempts() {
        let expectedSchedule = DeepgramWebSocketService.backoffSchedule
        XCTAssertEqual(expectedSchedule, [0.4, 1.0, 2.0, 4.0, 6.0])

        for attemptIndex in 0..<DeepgramWebSocketService.maxReconnectAttempts {
            let decision = DeepgramWebSocketService.evaluateReconnectDecision(
                errorCode: NSURLErrorNetworkConnectionLost,
                fallbackDescription: "network lost",
                isNetworkReachable: true,
                currentAttempts: attemptIndex
            )
            switch decision {
            case .retry(let attempt, let limit, let backoff, let isOffline, let statusMessage):
                XCTAssertEqual(attempt, attemptIndex + 1)
                XCTAssertEqual(limit, DeepgramWebSocketService.maxReconnectAttempts)
                XCTAssertEqual(backoff, expectedSchedule[attemptIndex], accuracy: 0.001)
                XCTAssertFalse(isOffline)
                XCTAssertTrue(statusMessage.contains("(\(attempt)/\(limit)"))
            default:
                XCTFail("Deneme \(attemptIndex) retry olmalı, gelen: \(decision)")
            }
        }

        // 5. deneme sonrası 6. hata -> exhausted (onConnectionLost / yerel motora düşüş tetiklenir)
        let exhausted = DeepgramWebSocketService.evaluateReconnectDecision(
            errorCode: NSURLErrorNetworkConnectionLost,
            fallbackDescription: "network lost",
            isNetworkReachable: true,
            currentAttempts: DeepgramWebSocketService.maxReconnectAttempts
        )
        switch exhausted {
        case .exhausted(let message):
            XCTAssertTrue(message.contains("Deepgram bağlantısı kurulamadı"))
            XCTAssertTrue(message.contains("Ağ bağlantısı kesildi"))
        default:
            XCTFail("Limit aşıldığında exhausted dönmeli, gelen: \(exhausted)")
        }
    }

    // MARK: - 3. Çevrimdışı (Offline) Hızlı Hata ve Tek Deneme Sınırı
    func testOfflineNetworkDropLimitsToSingleFastRetryBeforeFallback() {
        // İlk çevrimdışı hata -> 1.2 sn tek deneme
        let first = DeepgramWebSocketService.evaluateReconnectDecision(
            errorCode: NSURLErrorNotConnectedToInternet,
            fallbackDescription: "offline",
            isNetworkReachable: false,
            currentAttempts: 0
        )
        switch first {
        case .retry(let attempt, let limit, let backoff, let isOffline, let statusMessage):
            XCTAssertEqual(attempt, 1)
            XCTAssertEqual(limit, DeepgramWebSocketService.offlineMaxReconnectAttempts)
            XCTAssertEqual(backoff, DeepgramWebSocketService.offlineBackoffSeconds, accuracy: 0.001)
            XCTAssertTrue(isOffline)
            XCTAssertTrue(statusMessage.contains("İnternet kontrol ediliyor"))
        default:
            XCTFail("İlk çevrimdışı hata retry döndürmeli, gelen: \(first)")
        }

        // İkinci çevrimdışı hata -> anında exhausted (Apple Speech fallback devreye girer)
        let second = DeepgramWebSocketService.evaluateReconnectDecision(
            errorCode: NSURLErrorNotConnectedToInternet,
            fallbackDescription: "offline",
            isNetworkReachable: false,
            currentAttempts: 1
        )
        switch second {
        case .exhausted(let message):
            XCTAssertTrue(message.contains("İnternet bağlantısı yok"))
        default:
            XCTFail("Çevrimdışı limit dolunca exhausted dönmeli, gelen: \(second)")
        }
    }

    // MARK: - 4. NWPathMonitor Ağ Geri Geldiğinde Anında Yeniden Bağlanma Tetiklemesi
    func testPathRecoveryTriggersImmediateReconnectOnlyWhenActiveAndClosed() {
        let service = DeepgramWebSocketService()
        defer { service.stop() }

        // Senaryo A: Aktif oturum, soket kapalı, ağ kesikti -> ağ geldi => anında bağlanmalı
        service.setTestConnectionState(
            isActive: true,
            isSocketOpen: false,
            isNetworkReachable: false,
            reconnectAttempts: 1
        )
        let triggeredOnRecovery = service.handleNetworkPathChanged(isReachable: true, triggerReconnect: false)
        XCTAssertTrue(triggeredOnRecovery, "Ağ kesintisi sonrası bağlantı geldiğinde anında reconnect tetiklenmeli")

        // Senaryo B: Aktif oturum, soket zaten açık => tekrar bağlanmamalı
        service.setTestConnectionState(
            isActive: true,
            isSocketOpen: true,
            isNetworkReachable: false,
            reconnectAttempts: 0
        )
        let triggeredWhenAlreadyOpen = service.handleNetworkPathChanged(isReachable: true, triggerReconnect: false)
        XCTAssertFalse(triggeredWhenAlreadyOpen, "Soket zaten açıkken yeniden bağlanma tetiklenmemeli")

        // Senaryo C: Oturum kapalı (isActive == false) => ağ gelse de bağlanmamalı
        service.setTestConnectionState(
            isActive: false,
            isSocketOpen: false,
            isNetworkReachable: false,
            reconnectAttempts: 2
        )
        let triggeredWhenInactive = service.handleNetworkPathChanged(isReachable: true, triggerReconnect: false)
        XCTAssertFalse(triggeredWhenInactive, "Pasif oturumda ağ değişimi reconnect tetiklememeli")

        // Senaryo D: Ağ koptu (isReachable == false) => reconnect tetiklenmemeli
        service.setTestConnectionState(
            isActive: true,
            isSocketOpen: false,
            isNetworkReachable: true,
            reconnectAttempts: 1
        )
        let triggeredOnDrop = service.handleNetworkPathChanged(isReachable: false, triggerReconnect: false)
        XCTAssertFalse(triggeredOnDrop, "Ağ düşerken reconnect tetiklenmemeli")
    }

    // MARK: - 5. Pre-Roll Halka Tamponu Bellek Sınırı (48 KB Tavanı)
    func testPreRollBufferCapsMemoryAtMaxPreRollBytesDuringReconnect() {
        let service = DeepgramWebSocketService()
        defer { service.stop() }

        let chunk = Data(repeating: 0x2A, count: DeepgramWebSocketService.batchThresholdBytes) // 1280 byte
        var lastByteCount = 0
        // 80 paket = 102.4 KB gönder (48 KB tavanının 2 katından fazla)
        for _ in 0..<80 {
            let state = service.appendPreRollForTesting(chunk)
            lastByteCount = state.byteCount
            XCTAssertLessThanOrEqual(
                state.byteCount,
                DeepgramWebSocketService.maxPreRollBytes,
                "Pre-roll tamponu \(DeepgramWebSocketService.maxPreRollBytes) byte sınırını aşmamalı"
            )
        }
        XCTAssertGreaterThan(lastByteCount, 0)
        XCTAssertEqual(
            lastByteCount,
            (DeepgramWebSocketService.maxPreRollBytes / DeepgramWebSocketService.batchThresholdBytes) * DeepgramWebSocketService.batchThresholdBytes
        )
    }

    // MARK: - 6. Deepgram JSON Transkript Ayrıştırma (Ara / Kesin / Boş / Bozuk)
    func testDeepgramJSONParsingHandlesInterimFinalEmptyAndMalformedPayloads() {
        let service = DeepgramWebSocketService()
        var received: [(String, Bool)] = []

        service.start(
            apiKey: "",
            language: .turkish,
            model: .nova3,
            keyterms: [],
            onTranscript: { text, isFinal in
                received.append((text, isFinal))
            },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        // Gerçek soket açılmasını beklemeden sadece ayrıştırıcıyı doğrudan doğrula
        service.stop()

        // stop() sonrası onTranscript callback hâlâ bağlı; parseDeepgramJSON doğrudan test edilir
        let interimJSON = #"{"is_final":false,"channel":{"alternatives":[{"transcript":"merhaba dünya"}]}}"#
        let finalJSON = #"{"is_final":true,"channel":{"alternatives":[{"transcript":"kitap okuyorum"}]}}"#
        let emptyJSON = #"{"is_final":true,"channel":{"alternatives":[{"transcript":""}]}}"#
        let malformedJSON = #"{bozuk_json"#

        service.parseDeepgramJSON(interimJSON)
        service.parseDeepgramJSON(finalJSON)
        service.parseDeepgramJSON(emptyJSON)
        service.parseDeepgramJSON(malformedJSON)

        XCTAssertEqual(received.count, 2)
        XCTAssertEqual(received[0].0, "merhaba dünya")
        XCTAssertFalse(received[0].1)
        XCTAssertEqual(received[1].0, "kitap okuyorum")
        XCTAssertTrue(received[1].1)
    }

    // MARK: - 7. Sunucu 5xx ve 429 Hatalarında Yeniden Bağlanma Politikası
    func testTransientServerAndRateLimitErrorsRetryWithLocalizedMessage() {
        for code in [429, 502, 503] {
            let retryDecision = DeepgramWebSocketService.evaluateReconnectDecision(
                errorCode: code,
                fallbackDescription: "server error",
                isNetworkReachable: true,
                currentAttempts: 0
            )
            if case .retry(let attempt, let limit, let backoff, let isOffline, _) = retryDecision {
                XCTAssertEqual(attempt, 1)
                XCTAssertEqual(limit, 5)
                XCTAssertEqual(backoff, 0.4, accuracy: 0.001)
                XCTAssertFalse(isOffline)
            } else {
                XCTFail("Geçici HTTP \(code) hatası retry olmalı")
            }
        }
    }

    // MARK: - 8. HTTP 402 Kredi Bitişinde Oturumu Öldürmek Yerine Apple Speech Fallback Tetiklenir
    func testPaymentRequired402TriggersExhaustedFallbackToAppleSpeech() {
        let decision = DeepgramWebSocketService.evaluateReconnectDecision(
            errorCode: 402,
            fallbackDescription: "insufficient credits",
            isNetworkReachable: true,
            currentAttempts: 0
        )
        switch decision {
        case .exhausted(let message):
            XCTAssertTrue(message.contains("402"))
        default:
            XCTFail("HTTP 402 yerel motora geçiş için exhausted döndürmeli, gelen: \(decision)")
        }
    }

    // MARK: - 9. Deepgram EU Akış Ortası (Mid-Stream) Configure Keyterm JSON ve Dil Bazlı OCR Önbellek Anahtarı
    func testMidStreamConfigureKeytermsJSONAndLocaleScopedOCRCacheKey() {
        let json = DeepgramWebSocketService.buildConfigureKeytermsJSON(["  cumhuriyet ", "ve", "edebiyat", "Tanpınar"])
        XCTAssertNotNil(json)
        XCTAssertTrue(json?.contains("\"type\":\"Configure\"") == true || json?.contains("\"type\" : \"Configure\"") == true)
        XCTAssertTrue(json?.contains("\"keyterms\"") == true)
        XCTAssertTrue(json?.contains("cumhuriyet") == true)
        XCTAssertFalse(json?.contains("\"ve\"") == true, "3 karakterden kısa kelimeler filtrelenmeli")

        let trKey = PDFExtractor.ocrCacheFileName(documentID: "abc123", localeIdentifier: "tr_TR")
        let enKey = PDFExtractor.ocrCacheFileName(documentID: "abc123", localeIdentifier: "en_US")
        XCTAssertNotEqual(trKey, enKey, "Farklı dillerin OCR önbellekleri birbirini ezmemeli")
        XCTAssertEqual(trKey, "abc123_tr_TR.json")
    }

    func testHTTP400And404FailFastWithoutRetrying() {
        for code in [400, 404] {
            let decision = DeepgramWebSocketService.evaluateReconnectDecision(
                errorCode: code,
                fallbackDescription: "Bad request",
                isNetworkReachable: true,
                currentAttempts: 0
            )
            if case .fatalAuthError = decision {
                // Expected fast-fail
            } else {
                XCTFail("HTTP \(code) should fail fast as fatalAuthError, got \(decision)")
            }
        }
    }

    func testNumberExpansionLigaturesAndNumericExactGuard() {
        // Y1: Sayı genişletme (1071 -> bin yetmiş bir)
        let expandedTR = TextNormalizer.expandNumberToWords("1071", localeIdentifier: "tr-TR")
        XCTAssertEqual(expandedTR, ["bin", "yetmiş", "bir"])

        // O12: NFKC ligatür normalizasyonu
        XCTAssertEqual(TextNormalizer.normalizeWord("ﬁnal", localeIdentifier: "en-US"), "final")
        XCTAssertEqual(TextNormalizer.normalizeWord("oﬃce", localeIdentifier: "en-US"), "office")

        // O10: Farklı yıllar/sayılar yanlış eşleşmemeli, ğ düşmesi tanınmalı
        XCTAssertEqual(TextNormalizer.similarity("1990", "1991"), 0.0)
        XCTAssertGreaterThanOrEqual(TextNormalizer.similarity("ağaç", "aaç"), 0.90)

        // Y2: Tireli birleşik alternatifler
        let alts = TextNormalizer.compoundAlternatives(for: "sosyo-ekonomik", localeIdentifier: "tr-TR")
        XCTAssertTrue(alts.contains("sosyoekonomik"))
        XCTAssertTrue(alts.contains("sosyo"))
        XCTAssertTrue(alts.contains("ekonomik"))
    }

    func testHiddenDiagnosticsDefaultsOffAndMachMemoryPositive() throws {
        let emptyJSON = "{}".data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: emptyJSON)
        XCTAssertFalse(decoded.showHiddenDiagnosticsHUD)
        XCTAssertGreaterThan(LiveDiagnosticsMonitor.currentPhysicalMemoryMB(), 0.0)
    }

    func testDeepgramHostSeparationForEUAndManagement() {
        XCTAssertEqual(DeepgramWebSocketService.euHost, "api.eu.deepgram.com")
        XCTAssertEqual(DeepgramWebSocketService.managementHost, "api.deepgram.com")
        let url = DeepgramWebSocketService.buildListenURL(model: .nova3, language: .turkish, keyterms: ["hukuk"])
        XCTAssertEqual(url?.host, "api.eu.deepgram.com")
        XCTAssertTrue(url?.absoluteString.contains("endpointing=100") == true)
        XCTAssertEqual(url?.path, "/v1/listen")
    }
}
