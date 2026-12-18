import XCTest
@testable import PDFTakip

/// WebSocket backpressure, bounded FIFO audio queue, is_final/speech_final ayrımı,
/// yinelenen final koruması, tanı gecikmesi ayrımı ve aktif okuma sırasında PDF değişimi testleri.
final class CriticalReliabilityAndBackpressureTests: XCTestCase {

    // 1. Bounded audio queue: toplam tampon bellek sınırını asla aşmamalı
    func testBoundedAudioQueueMemoryAndDurationLimit() {
        let service = DeepgramWebSocketService()
        let chunk = Data(repeating: 0x11, count: DeepgramWebSocketService.batchThresholdBytes) // 1.280 B (40 ms)
        var lastBytes = 0
        for _ in 0..<80 {
            let res = service.appendPreRollForTesting(chunk)
            lastBytes = res.byteCount
        }
        XCTAssertLessThanOrEqual(lastBytes, DeepgramWebSocketService.maxPreRollBytes)
    }

    // 2. Queue overflow behavior: taşma sessiz olmamalı, drop ve overflow sayaçları artmalı
    func testQueueOverflowTracksDropsAndNeverGrowsUnbounded() {
        let service = DeepgramWebSocketService()
        let chunk = Data(repeating: 0x22, count: 4_000)
        for _ in 0..<20 {
            _ = service.appendPreRollForTesting(chunk)
        }
        XCTAssertGreaterThan(service.droppedAudioChunkCount, 0, "Taşma durumunda bırakılan paketler sessizce kaybolmamalı")
        XCTAssertGreaterThan(service.overflowEventCount, 0)
    }

    // 3. Old session audio rejection: yeni oturum başlarken eski tampon tamamen temizlenmeli
    func testOldSessionAudioRejectedOnNewStart() {
        let service = DeepgramWebSocketService()
        _ = service.appendPreRollForTesting(Data(repeating: 0xAA, count: 1_280))
        XCTAssertFalse(service.drainPreRollSnapshotForTesting().isEmpty)

        service.start(
            apiKey: "dummy-key",
            language: .turkish,
            onTranscript: { _, _ in },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()
        XCTAssertTrue(service.drainPreRollSnapshotForTesting().isEmpty, "Yeni oturum eski oturumun ses tamponunu taşımamalı")
        XCTAssertEqual(service.droppedAudioChunkCount, 0)
    }

    // 4. Ordered audio delivery: FIFO sırası korunmalı
    func testOrderedFIFOAudioDelivery() {
        let service = DeepgramWebSocketService()
        let c1 = Data([1, 2, 3, 4])
        let c2 = Data([5, 6, 7, 8])
        let c3 = Data([9, 10, 11, 12])
        _ = service.appendPreRollForTesting(c1)
        _ = service.appendPreRollForTesting(c2)
        _ = service.appendPreRollForTesting(c3)
        let snapshot = service.drainPreRollSnapshotForTesting()
        XCTAssertEqual(snapshot, [c1, c2, c3])
    }

    // 5. is_final / speech_final separation: iki alan birbirine karıştırılmamalı
    func testIsFinalAndSpeechFinalAreStrictlySeparated() {
        let service = DeepgramWebSocketService()
        var transcripts: [(String, Bool)] = []
        var speechFinals = 0
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, isFinal in transcripts.append((t, isFinal)) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()
        service.onSpeechFinal = { speechFinals += 1 }

        // Yalnızca is_final=true, speech_final=false
        service.parseDeepgramJSON(#"{"is_final":true,"speech_final":false,"channel":{"alternatives":[{"transcript":"birinci"}]}}"#)
        XCTAssertEqual(transcripts.last?.0, "birinci")
        XCTAssertEqual(transcripts.last?.1, true)
        XCTAssertEqual(speechFinals, 0)
        XCTAssertTrue(service.lastIsFinal)
        XCTAssertFalse(service.lastSpeechFinal)

        // Yalnızca speech_final=true, is_final=false
        service.parseDeepgramJSON(#"{"is_final":false,"speech_final":true,"channel":{"alternatives":[{"transcript":"ikinci"}]}}"#)
        XCTAssertEqual(transcripts.last?.0, "ikinci")
        XCTAssertEqual(transcripts.last?.1, false)
        XCTAssertEqual(speechFinals, 1)
        XCTAssertFalse(service.lastIsFinal)
        XCTAssertTrue(service.lastSpeechFinal)
    }

    // 6. Duplicate final transcript prevention
    func testDuplicateFinalTranscriptPrevented() {
        let service = DeepgramWebSocketService()
        var received: [String] = []
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, _ in received.append(t) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()

        let payload = #"{"is_final":true,"speech_final":false,"channel":{"alternatives":[{"transcript":"aynı segment"}]}}"#
        service.parseDeepgramJSON(payload)
        service.parseDeepgramJSON(payload)
        XCTAssertEqual(received.count, 1, "Aynı final segment iki kez yayınlanmamalı")
    }

    // 7. Interim result immediate delivery (finalization beklemeden)
    func testInterimResultDeliveredImmediatelyWithoutWaitingForFinal() {
        let service = DeepgramWebSocketService()
        var received: [(String, Bool)] = []
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, f in received.append((t, f)) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()

        service.parseDeepgramJSON(#"{"is_final":false,"speech_final":false,"channel":{"alternatives":[{"transcript":"anlık"}]}}"#)
        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received[0].0, "anlık")
        XCTAssertEqual(received[0].1, false)
    }

    // 8. Diagnostic latency separated from live STT telemetry
    @MainActor
    func testDiagnosticLatencySeparatedFromLiveSTT() {
        let coordinator = SpeechPipelineCoordinator()
        let telemetry = coordinator.latencyTelemetry
        XCTAssertEqual(telemetry.httpDiagnosticMs, 0.0)
        XCTAssertEqual(telemetry.mainActorDeliveryMs, 0.0)
        XCTAssertEqual(telemetry.webSocketSendMs, 0.0)
    }

    // 9. PDF replacement during active recognition resets matcher state cleanly
    func testPDFReplacementDuringActiveRecognitionResetsState() {
        let tokensA = ["birinci", "kitap", "metni"].enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let tokensB = ["farkli", "belge", "icerigi"].enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokensA, localeIdentifier: "tr_TR")
        XCTAssertEqual(engine.processTranscript("birinci kitap", isFinal: true, source: .deepgram)?.newWordIndex, 1)

        engine.configure(tokens: tokensB, localeIdentifier: "tr_TR")
        XCTAssertNil(engine.processTranscript("metni", isFinal: true, source: .deepgram))
        XCTAssertEqual(engine.processTranscript("farkli belge", isFinal: true, source: .deepgram)?.newWordIndex, 1)
    }

    // 10. WebSocket reconnect during active audio triggers immediate recovery only when active & closed
    func testWebSocketReconnectDuringActiveAudioPreservesSessionGuard() {
        let service = DeepgramWebSocketService()
        service.setTestConnectionState(isActive: true, isSocketOpen: false, isNetworkReachable: false, reconnectAttempts: 1)
        let shouldReconnect = service.handleNetworkPathChanged(isReachable: true, triggerReconnect: false)
        XCTAssertTrue(shouldReconnect)

        service.setTestConnectionState(isActive: false, isSocketOpen: false, isNetworkReachable: false, reconnectAttempts: 1)
        let shouldNotReconnect = service.handleNetworkPathChanged(isReachable: true, triggerReconnect: false)
        XCTAssertFalse(shouldNotReconnect)
    }

    // MARK: - Final Reliability Closure Regression Tests

    func testSameWordDifferentAudioSegmentsPreserved() {
        let service = DeepgramWebSocketService()
        var received: [String] = []
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, _ in received.append(t) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()

        // Aynı kelime iki farklı ses aralığından (start: 1.00 ve start: 1.45) geldiğinde ikisi de korunmalı
        service.parseDeepgramJSON(#"{"is_final":true,"start":1.00,"duration":0.30,"channel":{"alternatives":[{"transcript":"bir"}]}}"#)
        service.parseDeepgramJSON(#"{"is_final":true,"start":1.45,"duration":0.30,"channel":{"alternatives":[{"transcript":"bir"}]}}"#)
        XCTAssertEqual(received, ["bir", "bir"], "Farklı ses aralıklarındaki aynı kelime yanlışlıkla silinmemeli")
    }

    func testDuplicateSegmentRejected() {
        let service = DeepgramWebSocketService()
        var received: [String] = []
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, _ in received.append(t) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()

        let sameSegment = #"{"is_final":true,"start":2.50,"duration":0.40,"channel":{"alternatives":[{"transcript":"evet"}]}}"#
        service.parseDeepgramJSON(sameSegment)
        service.parseDeepgramJSON(sameSegment)
        XCTAssertEqual(received.count, 1, "Aynı segment kimliğine sahip yinelenen final mesajı reddedilmeli")
    }

    func testQueueOverflowTriggersRecovery() {
        let service = DeepgramWebSocketService()
        var overflowCallbacks = 0
        var totalDroppedReported = 0
        service.onAudioQueueOverflow = { dropped in
            overflowCallbacks += 1
            totalDroppedReported += dropped
        }
        let bigChunk = Data(repeating: 0x33, count: 8_000)
        for _ in 0..<10 {
            _ = service.appendPreRollForTesting(bigChunk)
        }
        XCTAssertGreaterThan(overflowCallbacks, 0, "Kuyruk taşması sessiz kalmamalı, kurtarma geri çağrısını tetiklemeli")
        XCTAssertGreaterThan(totalDroppedReported, 0)
    }

    func testAudioLossNeverCausesUnsafeCursorJump() {
        let words = ["giris", "cumlesi"] + (0..<12).map { "ara\($0)" } + ["uzakkelime", "devam"]
        let tokens = words.enumerated().map { i, w in
            WordToken(id: i, index: i, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        let engine = WordMatcherEngine()
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 10, localeIdentifier: "tr_TR")
        _ = engine.processTranscript("giris cumlesi", isFinal: true, source: .deepgram)

        // Ses kaybı bildirimi -> recoveringFromStall + pending sıçrama temizliği
        engine.notifyAudioDiscontinuity()
        XCTAssertEqual(engine.trackingState, .recoveringFromStall)
        // Uzak tek kelimeyle güvensiz sıçrama yapmamalı
        let jump = engine.processTranscript("uzakkelime", isFinal: true, source: .deepgram)
        XCTAssertNil(jump, "Ses kaybı sonrası bağlamsız uzak tek kelimeyle imleç sıçramamalı")
    }

    func testOldSessionAudioNeverReplayed() {
        let service = DeepgramWebSocketService()
        _ = service.appendPreRollForTesting(Data(repeating: 0xEE, count: 2_560))
        XCTAssertFalse(service.drainPreRollSnapshotForTesting().isEmpty)

        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { _, _ in },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()
        XCTAssertTrue(service.drainPreRollSnapshotForTesting().isEmpty)
    }

    func testInterimTranscriptDisplayedWithoutFinal() {
        let service = DeepgramWebSocketService()
        var received: [(String, Bool)] = []
        service.start(
            apiKey: "dummy",
            language: .turkish,
            onTranscript: { t, isFinal in received.append((t, isFinal)) },
            onStatusChange: { _ in },
            onError: { _ in }
        )
        service.stop()

        service.parseDeepgramJSON(#"{"is_final":false,"speech_final":false,"start":0.2,"duration":0.15,"channel":{"alternatives":[{"transcript":"merhaba"}]}}"#)
        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received[0].0, "merhaba")
        XCTAssertFalse(received[0].1)
    }

    @MainActor
    func testStaleDiagnosticGenerationUpdateIgnored() {
        let coordinator = SpeechPipelineCoordinator()
        let firstGen = coordinator.beginDiagnosticGeneration()
        XCTAssertTrue(coordinator.isCurrentDiagnosticGeneration(firstGen))

        // Yeni bir STT Motor Testi basladiginda eski diagnosticGeneration gecersiz kalmali
        let secondGen = coordinator.beginDiagnosticGeneration()
        XCTAssertFalse(coordinator.isCurrentDiagnosticGeneration(firstGen), "Eski global dogrulama oturumu yeni testi ezmemeli")
        XCTAssertTrue(coordinator.isCurrentDiagnosticGeneration(secondGen))
    }

    @MainActor
    func testEndToEndLatencyInstrumentation() {
        let coordinator = SpeechPipelineCoordinator()
        coordinator.markSessionTimingStart(at: 100.0)
        coordinator.recordFirstInterimIfNeeded(isFinal: false, at: 100.185)
        // Ikinci interim ilk interim olcumunu ezmemeli
        coordinator.recordFirstInterimIfNeeded(isFinal: false, at: 100.900)
        coordinator.recordSwiftUIPresentationLatencyMs(0.42)
        let t = coordinator.latencyTelemetry
        XCTAssertEqual(t.firstInterimTranscriptMs, 185.0, accuracy: 0.5)
        XCTAssertEqual(t.swiftUIPresentationMs, 0.42, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(t.audioCaptureIntervalMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.audioPreprocessMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.webSocketQueueMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.webSocketSendMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.transcriptParseMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.mainActorDeliveryMs, 0.0)
        XCTAssertGreaterThanOrEqual(t.httpDiagnosticMs, 0.0)
    }

    func testPersistentWebSocketTimeoutsAndFailoverURLSupport() {
        XCTAssertGreaterThanOrEqual(DeepgramWebSocketService.requestTimeoutSeconds, 30.0, "Kısa duraklamalarda soket kesilmemeli")
        XCTAssertGreaterThanOrEqual(DeepgramWebSocketService.resourceTimeoutSeconds, 3600.0, "Uzun okuma oturumlarında 5 dakikalık kesinti olmamalı")
        let euURL = DeepgramWebSocketService.buildListenURL(model: .nova3, language: .turkish, keyterms: [])
        let globalURL = DeepgramWebSocketService.buildListenURL(model: .nova3, language: .turkish, keyterms: [], host: DeepgramWebSocketService.managementHost)
        XCTAssertEqual(euURL?.host, DeepgramWebSocketService.euHost)
        XCTAssertEqual(globalURL?.host, DeepgramWebSocketService.managementHost)
        XCTAssertEqual(DeepgramWebSocketService.batchThresholdBytes, 1_280, "40 ms (1280 B @ 16 kHz Int16) kararlı paket boyutu korunmalı")
        XCTAssertTrue(euURL?.absoluteString.contains("endpointing=100") == true)
    }

}
