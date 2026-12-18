import Foundation
import AVFAudio
import Network

/// AVAudioEngine'den gelen ham ses tamponlarını 16kHz Int16 PCM'e dönüştürüp
/// 40 ms paketleme, pre-roll tamponu, tekrar kullanılabilir URLSession (EU uç noktası + ön ısıtma)
/// ve NWPathMonitor anlık ağ takibi ile Deepgram'a düşük gecikmeli aktaran Pro motor.
final class DeepgramWebSocketService {
    static let euHost = "api.eu.deepgram.com"
    /// Deepgram yonetim API'si (/v1/projects) yalnizca global host uzerinde hizmet verir; EU host'ta 404 doner.
    static let managementHost = "api.deepgram.com"
    static let batchThresholdBytes = 1_280 // 40 ms @ 16 kHz Int16 mono (640 örnek x 2 byte)
    static let maxPreRollBytes = 48_000    // ~1.5 sn pre-roll ses tamponu

    private let sendLock = NSLock()
    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "com.tlectio.deepgram.netpath", qos: .utility)

    private let delegateBridge: WebSocketDelegateBridge
    private let urlSession: URLSession
    private var webSocketTask: URLSessionWebSocketTask?
    private var audioConverter: AVAudioConverter?
    private var sourceFormat: AVAudioFormat?
    private var reusablePCMBuffer: AVAudioPCMBuffer?
    private var keepAliveTimer: DispatchSourceTimer?
    private let keepAliveQueue = DispatchQueue(label: "com.tlectio.deepgram.keepalive", qos: .utility)
    private(set) var activeHost: String = DeepgramWebSocketService.euHost
    private var preferredHost: String = DeepgramWebSocketService.euHost
    private var lastAudioSentAt: CFAbsoluteTime = 0
    private var consecutivePingFailures: Int = 0
    static let maxConsecutivePingFailures = 3
    static let keepAliveIntervalSeconds: TimeInterval = 4.5
    static let requestTimeoutSeconds: TimeInterval = 30.0
    static let resourceTimeoutSeconds: TimeInterval = 86_400.0
    static let reconnectPreRollCapBytes = 10_240 // ~320 ms @ 16 kHz Int16 mono (eski ses yığılmasını önler)

    private var pendingBatchData = Data()
    private var preRollChunks: [Data] = []
    private var preRollByteCount = 0
    private var isSocketOpen = false
    private var isNetworkReachable = true
    private var lastPrewarmTime: CFAbsoluteTime = 0

    private var isActive = false
    private var connectionGeneration: UInt64 = 0
    private var reconnectAttempts = 0
    private(set) var activeConfiguredKeyterms: [String] = []
    private(set) var isConfigurePending = false
    static let maxInFlightSends = 25
    private(set) var inFlightSendCount = 0
    private(set) var droppedAudioChunkCount: Int = 0
    private(set) var overflowEventCount: Int = 0
    private(set) var lastIsFinal: Bool = false
    private(set) var lastSpeechFinal: Bool = false
    private(set) var speechFinalEventCount: Int = 0
    private var lastFinalSegmentKey: String = ""
    private var lastFinalEmittedAt: CFAbsoluteTime = 0
    private var preRollEnqueuedAt: [CFAbsoluteTime] = []
    private(set) var lastWebSocketQueueMs: Double = 0.0
    private(set) var lastTranscriptParseMs: Double = 0.0
    private(set) var lastAudioSendLatencyMs: Double = 0.0
    private(set) var lastReceiveToParseMs: Double = 0.0
    private(set) var lastTranscriptCursorLatencyMs: Double = 0.0
    private var submittedAudioBytes: Int64 = 0
    private let jsonDecoder = JSONDecoder()
    var onSpeechFinal: (() -> Void)?
    var onAudioQueueOverflow: ((Int) -> Void)?
    private var inflightKeyterms: [String]?
    private var queuedKeyterms: [String]?
    static let maxReconnectAttempts = 5
    static let offlineMaxReconnectAttempts = 1
    static let offlineBackoffSeconds: TimeInterval = 1.2
    static let backoffSchedule: [TimeInterval] = [0.4, 1.0, 2.0, 4.0, 6.0]

    enum ReconnectDecision: Equatable {
        case fatalAuthError(message: String)
        case retry(attempt: Int, limit: Int, backoffSeconds: TimeInterval, isOffline: Bool, statusMessage: String)
        case exhausted(message: String)
    }

    static func evaluateReconnectDecision(
        errorCode: Int,
        fallbackDescription: String,
        isNetworkReachable: Bool,
        currentAttempts: Int
    ) -> ReconnectDecision {
        // O1: 400/404 gibi kalıcı yapılandırma hatalarında 5 kez yeniden deneyip 13 sn bekleme
        if errorCode == -1011 || errorCode == 400 || errorCode == 401 || errorCode == 403 || errorCode == 404 {
            let msg = localizedErrorMessage(code: errorCode, fallback: fallbackDescription)
            return .fatalAuthError(message: msg)
        }
        // HTTP 402 (kredi yetersiz): Oturumu kapatmak yerine onConnectionLost tetikleyerek Apple Speech'e geç
        if errorCode == 402 {
            let msg = localizedErrorMessage(code: errorCode, fallback: fallbackDescription)
            return .exhausted(message: msg)
        }

        let offline = !isNetworkReachable || errorCode == NSURLErrorNotConnectedToInternet
        let attemptLimit = offline ? offlineMaxReconnectAttempts : maxReconnectAttempts
        if currentAttempts >= attemptLimit {
            let reason = localizedErrorMessage(code: errorCode, fallback: fallbackDescription)
            return .exhausted(message: "Deepgram bağlantısı kurulamadı: \(reason)")
        }

        let nextAttempt = currentAttempts + 1
        let backoff: TimeInterval = offline
            ? offlineBackoffSeconds
            : backoffSchedule[min(nextAttempt - 1, backoffSchedule.count - 1)]
        let netHint = offline ? "İnternet kontrol ediliyor" : "Deepgram EU yeniden bağlanıyor"
        let backoffLabel = backoff < 1.0 ? String(format: "%.1f sn", backoff) : "\(Int(backoff.rounded())) sn"
        let status = "\(netHint) (\(nextAttempt)/\(attemptLimit) • \(backoffLabel))..."
        return .retry(
            attempt: nextAttempt,
            limit: attemptLimit,
            backoffSeconds: backoff,
            isOffline: offline,
            statusMessage: status
        )
    }
    private var reconnectWorkItem: DispatchWorkItem?

    private var apiKey: String = ""
    private var language: SpeechLanguage = .turkish
    private var model: DeepgramModelOption = .nova3
    private var keyterms: [String] = []
    private var onTranscript: ((String, Bool) -> Void)?
    private var onStatusChange: ((String) -> Void)?
    private var onError: ((String) -> Void)?
    private var onReconnected: (() -> Void)?
    private var onConnectionLost: ((String) -> Void)?
    var onNetworkRestored: (() -> Void)?

    private let targetFormat: AVAudioFormat? = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16_000,
        channels: 1,
        interleaved: true
    )

    /// Deepgram EU Nova-3 akış ortası (mid-stream) keyterm güncelleme paketi oluşturur.
    static func buildConfigureKeytermsJSON(_ keyterms: [String]) -> String? {
        let cleaned = Array(
            keyterms
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.count >= 3 }
                .prefix(45)
        )
        guard !cleaned.isEmpty else { return nil }
        let payload: [String: Any] = [
            "type": "Configure",
            "keyterms": cleaned
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    /// Güncel sayfa/bölüm kelimelerini bir sonraki bağlantı/yeniden bağlanma için saklar.
    /// Not: Deepgram /v1/listen canlı WebSocket akışına orta-akış Configure çerçevesi gönderilmez
    /// (bazı uç noktalarda bağlantıyı düşürebilir); keyterm'ler yalnızca URL sorgusunda iletilir.
    func updateKeytermsMidStream(_ newKeyterms: [String]) {
        guard model == .nova3 else { return }
        let cleaned = Array(
            newKeyterms
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.count >= 3 }
                .prefix(45)
        )
        guard !cleaned.isEmpty else { return }
        sendLock.lock()
        self.keyterms = cleaned
        self.activeConfiguredKeyterms = cleaned
        sendLock.unlock()
    }

    static var prewarmURL: URL? {
        URL(string: "https://\(euHost)/v1/listen")
    }

    init() {
        pendingBatchData.reserveCapacity(Self.batchThresholdBytes * 2)

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = Self.requestTimeoutSeconds
        config.timeoutIntervalForResource = Self.resourceTimeoutSeconds
        config.httpMaximumConnectionsPerHost = 4
        // O13: Sideloadly derlemelerinde Multipath entitlement bulunmadığından standart rota kullanılır
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        config.networkServiceType = .responsiveData

        let bridge = WebSocketDelegateBridge()
        self.delegateBridge = bridge
        self.urlSession = URLSession(configuration: config, delegate: bridge, delegateQueue: nil)
        bridge.onDidOpen = { [weak self] task in
            self?.handleSocketOpened(task)
        }
        // didCloseWith doğrudan task.receive(.failure) tarafından tek noktadan yönetilir (çift reconnect yarışı yok)

        startPathMonitor()
    }

    deinit {
        pathMonitor.cancel()
        stop()
        urlSession.invalidateAndCancel()
    }

    static func buildListenURL(
        model: DeepgramModelOption,
        language: SpeechLanguage,
        keyterms: [String],
        host: String = euHost
    ) -> URL? {
        guard var components = URLComponents(string: "wss://\(host)/v1/listen") else {
            return nil
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "model", value: model.rawValue),
            URLQueryItem(name: "language", value: language.deepgramCode),
            URLQueryItem(name: "encoding", value: "linear16"),
            URLQueryItem(name: "sample_rate", value: "16000"),
            URLQueryItem(name: "channels", value: "1"),
            URLQueryItem(name: "interim_results", value: "true"),
            URLQueryItem(name: "smart_format", value: "false"),
            URLQueryItem(name: "punctuate", value: "false"),
            URLQueryItem(name: "endpointing", value: "100"),
            URLQueryItem(name: "mip_opt_out", value: "true")
        ]
        if model == .nova3 && !keyterms.isEmpty {
            for term in keyterms {
                items.append(URLQueryItem(name: "keyterm", value: term))
            }
        }
        components.queryItems = items
        return components.url
    }

    static func localizedErrorMessage(code: Int, fallback: String) -> String {
        switch code {
        case 400:
            return "Deepgram istek parametreleri geçersiz (HTTP 400)."
        case -1011, 401, 403:
            return "Deepgram API anahtarı geçersiz veya yetkisiz. Ayarlardan anahtarınızı kontrol edin."
        case 402:
            return "Deepgram hesap kredisi yetersiz (HTTP 402)."
        case 404:
            return "Seçilen Deepgram modeli bulunamadı (HTTP 404)."
        case 429:
            return "Deepgram istek sınırı aşıldı; lütfen kısa süre sonra tekrar deneyin (HTTP 429)."
        case 500...599:
            return "Deepgram sunucusu geçici olarak yanıt veremiyor (HTTP \(code))."
        case NSURLErrorNotConnectedToInternet:
            return "İnternet bağlantısı yok. Bağlantıyı kontrol edip yeniden deneyin."
        case NSURLErrorTimedOut:
            return "Deepgram bağlantısı zaman aşımına uğradı."
        case NSURLErrorNetworkConnectionLost:
            return "Ağ bağlantısı kesildi."
        case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost:
            return "Deepgram sunucusuna ulaşılamıyor."
        default:
            return fallback
        }
    }

    /// PDF açıldığında veya uygulama öne geldiğinde DNS + TCP + TLS 1.3 oturumunu önceden ısıtır.
    func prewarmConnection() {
        guard let url = Self.prewarmURL else { return }
        let now = CFAbsoluteTimeGetCurrent()
        sendLock.lock()
        let shouldRun = isNetworkReachable && !isActive && (now - lastPrewarmTime >= 30.0)
        if shouldRun {
            lastPrewarmTime = now
        }
        sendLock.unlock()
        guard shouldRun else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 4.0
        request.networkServiceType = .responsiveData
        let task = urlSession.dataTask(with: request) { _, _, _ in }
        task.priority = URLSessionTask.highPriority
        task.resume()
    }

    func start(
        apiKey: String,
        language: SpeechLanguage,
        model: DeepgramModelOption = .nova3,
        keyterms: [String] = [],
        onTranscript: @escaping (String, Bool) -> Void,
        onStatusChange: @escaping (String) -> Void,
        onError: @escaping (String) -> Void,
        onReconnected: (() -> Void)? = nil,
        onConnectionLost: ((String) -> Void)? = nil
    ) {
        stop()

        self.apiKey = apiKey
        self.language = language
        self.model = model
        self.keyterms = Array(keyterms.prefix(35))
        self.onTranscript = onTranscript
        self.onStatusChange = onStatusChange
        self.onError = onError
        self.onReconnected = onReconnected
        self.onConnectionLost = onConnectionLost

        sendLock.lock()
        self.connectionGeneration &+= 1
        self.isActive = true
        self.isSocketOpen = false
        self.reconnectAttempts = 0
        self.activeHost = self.preferredHost
        self.lastAudioSentAt = CFAbsoluteTimeGetCurrent()
        self.consecutivePingFailures = 0
        self.activeConfiguredKeyterms = self.keyterms
        self.isConfigurePending = false
        self.inflightKeyterms = nil
        self.queuedKeyterms = nil
        self.pendingBatchData.removeAll(keepingCapacity: true)
        self.preRollChunks.removeAll(keepingCapacity: true)
        preRollEnqueuedAt.removeAll(keepingCapacity: true)
        self.preRollEnqueuedAt.removeAll(keepingCapacity: true)
        self.preRollByteCount = 0
        self.inFlightSendCount = 0
        self.droppedAudioChunkCount = 0
        self.overflowEventCount = 0
        self.lastFinalSegmentKey = ""
        self.lastFinalEmittedAt = 0
        self.submittedAudioBytes = 0
        self.lastTranscriptCursorLatencyMs = 0.0
        sendLock.unlock()

        connectWebSocket()
        startKeepAliveTimer()
    }

    func stop() {
        sendLock.lock()
        connectionGeneration &+= 1
        isActive = false
        isSocketOpen = false
        isConfigurePending = false
        inflightKeyterms = nil
        queuedKeyterms = nil
        let task = webSocketTask
        webSocketTask = nil
        audioConverter = nil
        sourceFormat = nil
        pendingBatchData.removeAll(keepingCapacity: true)
        preRollChunks.removeAll(keepingCapacity: true)
        preRollEnqueuedAt.removeAll(keepingCapacity: true)
        preRollByteCount = 0
        sendLock.unlock()

        keepAliveQueue.async { [weak self] in
            self?.keepAliveTimer?.cancel()
            self?.keepAliveTimer = nil
        }

        let cleanupMainResources = { [weak self] in
            self?.reconnectWorkItem?.cancel()
            self?.reconnectWorkItem = nil
        }
        if Thread.isMainThread {
            cleanupMainResources()
        } else {
            DispatchQueue.main.async(execute: cleanupMainResources)
        }

        if let task {
            task.send(.string(#"{"type":"CloseStream"}"#)) { _ in }
            task.cancel(with: .normalClosure, reason: nil)
        }
    }

    /// AVAudioEngine tap thread'inden çağrılır; sesi 16kHz linear16 PCM'e dönüştürüp
    /// 40 ms paketler halinde (soket açılana kadar pre-roll kuyruğunda tutarak) WebSocket'e gönderir.
    func sendAudioBuffer(_ buffer: AVAudioPCMBuffer, inputFormat: AVAudioFormat) {
        guard let targetFormat = targetFormat else { return }

        sendLock.lock()
        guard isActive else {
            sendLock.unlock()
            return
        }
        var converterCreationFailed = false
        if sourceFormat != inputFormat || audioConverter == nil {
            sourceFormat = inputFormat
            audioConverter = AVAudioConverter(from: inputFormat, to: targetFormat)
            converterCreationFailed = (audioConverter == nil)
        }
        let converter = audioConverter
        sendLock.unlock()

        if converterCreationFailed {
            stop()
            onError?("Ses formatı Deepgram (16 kHz PCM) için dönüştürülemedi.")
            return
        }
        guard let converter = converter else { return }

        let ratio = targetFormat.sampleRate / inputFormat.sampleRate
        let outputFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        sendLock.lock()
        if reusablePCMBuffer == nil || (reusablePCMBuffer?.frameCapacity ?? 0) < outputFrameCapacity {
            reusablePCMBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCapacity)
        }
        let pcmBuffer = reusablePCMBuffer
        sendLock.unlock()
        guard let pcmBuffer = pcmBuffer else { return }
        pcmBuffer.frameLength = 0

        var hasProvidedInput = false
        var conversionError: NSError?
        _ = converter.convert(to: pcmBuffer, error: &conversionError) { _, outStatus in
            if hasProvidedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            hasProvidedInput = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard conversionError == nil,
              pcmBuffer.frameLength > 0,
              let channelData = pcmBuffer.int16ChannelData else {
            return
        }

        let sampleBuffer = UnsafeBufferPointer(start: channelData.pointee, count: Int(pcmBuffer.frameLength))

        sendLock.lock()
        guard isActive else {
            sendLock.unlock()
            return
        }
        pendingBatchData.append(sampleBuffer)
        guard pendingBatchData.count >= Self.batchThresholdBytes else {
            sendLock.unlock()
            return
        }
        let chunk = pendingBatchData
        pendingBatchData.removeAll(keepingCapacity: true)

        // Doğrudan engelsiz gönderim hızlı yolu (soket açık ve pre-roll boşken sıfır kuyruk gecikmesi)
        if isSocketOpen, preRollChunks.isEmpty, let task = webSocketTask {
            let gen = connectionGeneration
            lastWebSocketQueueMs = 0.0
            sendLock.unlock()
            sendSingleChunkDirect(task: task, chunk: chunk, generation: gen)
            return
        }

        // Soket henüz açılmadıysa veya pre-roll boşaltılıyorsa FIFO tamponuna ekle
        let droppedNow = enqueuePreRollLocked(chunk)
        let toSend = dequeueSendableChunksLocked()
        let overflowCb = (droppedNow > 0) ? onAudioQueueOverflow : nil
        sendLock.unlock()
        if droppedNow > 0 {
            overflowCb?(droppedNow)
        }
        dispatchChunks(toSend)
    }

    private func sendSingleChunkDirect(task: URLSessionWebSocketTask, chunk: Data, generation: UInt64) {
        guard !chunk.isEmpty else { return }
        let sendStart = CFAbsoluteTimeGetCurrent()
        let chunkByteCount = Int64(chunk.count)
        task.send(.data(chunk)) { [weak self] error in
            guard let self else { return }
            let elapsed = (CFAbsoluteTimeGetCurrent() - sendStart) * 1000.0
            self.sendLock.lock()
            if self.connectionGeneration == generation {
                self.lastAudioSendLatencyMs = elapsed
                if error == nil {
                    self.submittedAudioBytes += chunkByteCount
                    self.lastAudioSentAt = CFAbsoluteTimeGetCurrent()
                }
            }
            self.sendLock.unlock()
        }
    }

    @discardableResult
    private func enqueuePreRollLocked(_ chunk: Data) -> Int {
        let now = CFAbsoluteTimeGetCurrent()
        preRollChunks.append(chunk)
        preRollEnqueuedAt.append(now)
        preRollByteCount += chunk.count
        var droppedThisCall = 0
        while preRollByteCount > Self.maxPreRollBytes && !preRollChunks.isEmpty {
            let dropped = preRollChunks.removeFirst()
            if !preRollEnqueuedAt.isEmpty { preRollEnqueuedAt.removeFirst() }
            preRollByteCount -= dropped.count
            droppedAudioChunkCount += 1
            droppedThisCall += 1
        }
        if droppedThisCall > 0 {
            overflowEventCount += 1
        }
        return droppedThisCall
    }

    private func dequeueSendableChunksLocked() -> [(URLSessionWebSocketTask, Data, UInt64)] {
        guard isActive, isSocketOpen, let task = webSocketTask else { return [] }
        var batch: [(URLSessionWebSocketTask, Data, UInt64)] = []
        let gen = connectionGeneration
        let now = CFAbsoluteTimeGetCurrent()
        while inFlightSendCount < Self.maxInFlightSends && !preRollChunks.isEmpty {
            let nextChunk = preRollChunks.removeFirst()
            if !preRollEnqueuedAt.isEmpty {
                let enqTime = preRollEnqueuedAt.removeFirst()
                lastWebSocketQueueMs = max(0.0, (now - enqTime) * 1000.0)
            }
            preRollByteCount = max(0, preRollByteCount - nextChunk.count)
            inFlightSendCount += 1
            batch.append((task, nextChunk, gen))
        }
        return batch
    }

    private func dispatchChunks(_ batch: [(URLSessionWebSocketTask, Data, UInt64)]) {
        for (task, chunk, gen) in batch {
            guard !chunk.isEmpty else {
                sendLock.lock()
                if connectionGeneration == gen {
                    inFlightSendCount = max(0, inFlightSendCount - 1)
                }
                sendLock.unlock()
                continue
            }
            let sendStart = CFAbsoluteTimeGetCurrent()
            let chunkByteCount = Int64(chunk.count)
            task.send(.data(chunk)) { [weak self] error in
                guard let self else { return }
                let elapsed = (CFAbsoluteTimeGetCurrent() - sendStart) * 1000.0
                self.sendLock.lock()
                let isCurrent = (self.connectionGeneration == gen)
                if isCurrent {
                    self.inFlightSendCount = max(0, self.inFlightSendCount - 1)
                    self.lastAudioSendLatencyMs = elapsed
                    if error == nil {
                        self.submittedAudioBytes += chunkByteCount
                        self.lastAudioSentAt = CFAbsoluteTimeGetCurrent()
                    }
                }
                let nextBatch = isCurrent ? self.dequeueSendableChunksLocked() : []
                self.sendLock.unlock()
                if !nextBatch.isEmpty {
                    self.dispatchChunks(nextBatch)
                }
            }
        }
    }

    /// Test yardımcısı: kuyrukta bekleyen paketleri FIFO sırasıyla döndürür.
    func drainPreRollSnapshotForTesting() -> [Data] {
        sendLock.lock()
        let copy = preRollChunks
        sendLock.unlock()
        return copy
    }

    private func handleSocketOpened(_ openedTask: URLSessionWebSocketTask) {
        sendLock.lock()
        guard isActive, webSocketTask === openedTask else {
            sendLock.unlock()
            return
        }
        isSocketOpen = true
        consecutivePingFailures = 0
        let gen = connectionGeneration
        var chunksToFlush = preRollChunks
        preRollChunks.removeAll(keepingCapacity: true)
        preRollEnqueuedAt.removeAll(keepingCapacity: true)
        preRollByteCount = 0
        if !pendingBatchData.isEmpty {
            chunksToFlush.append(pendingBatchData)
            pendingBatchData.removeAll(keepingCapacity: true)
        }
        sendLock.unlock()

        for chunk in chunksToFlush where !chunk.isEmpty {
            sendSingleChunkDirect(task: openedTask, chunk: chunk, generation: gen)
        }
    }

    private func handleSocketClosedByServer(_ closedTask: URLSessionWebSocketTask, closeCode: URLSessionWebSocketTask.CloseCode) {
        sendLock.lock()
        let shouldRecover = isActive && (webSocketTask === closedTask) && (closeCode != .normalClosure)
        let gen = connectionGeneration
        if shouldRecover {
            isSocketOpen = false
        }
        sendLock.unlock()
        guard shouldRecover else { return }
        scheduleProactiveReconnect(generation: gen, reason: "Deepgram sunucusu bağlantıyı kapattı (kod \(closeCode.rawValue))")
    }

    private func scheduleProactiveReconnect(generation: UInt64, reason: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.sendLock.lock()
            let stillActive = self.isActive && self.connectionGeneration == generation
            if stillActive {
                self.isSocketOpen = false
                if self.activeHost == Self.euHost {
                    self.activeHost = Self.managementHost
                    self.preferredHost = Self.managementHost
                }
            }
            self.sendLock.unlock()
            guard stillActive else { return }
            self.onStatusChange?("\(reason) — anında yeniden bağlanıyor...")
            self.reconnectWorkItem?.cancel()
            self.reconnectWorkItem = nil
            self.connectWebSocket()
        }
    }

    @discardableResult
    func handleNetworkPathChanged(isReachable reachable: Bool, triggerReconnect: Bool = true) -> Bool {
        sendLock.lock()
        let wasReachable = isNetworkReachable
        isNetworkReachable = reachable
        let becameOnline = !wasReachable && reachable
        let shouldReconnectNow = reachable && isActive && !isSocketOpen && (!wasReachable || reconnectAttempts > 0)
        sendLock.unlock()

        if becameOnline {
            onNetworkRestored?()
        }

        if shouldReconnectNow && triggerReconnect {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.sendLock.lock()
                let stillNeeded = self.isActive && !self.isSocketOpen
                self.sendLock.unlock()
                guard stillNeeded else { return }
                self.reconnectWorkItem?.cancel()
                self.reconnectWorkItem = nil
                self.onStatusChange?("Ağ algılandı — Deepgram anında yeniden bağlanıyor...")
                self.connectWebSocket()
            }
        }
        return shouldReconnectNow
    }

    func appendPreRollForTesting(_ chunk: Data) -> (chunkCount: Int, byteCount: Int) {
        sendLock.lock()
        let droppedNow = enqueuePreRollLocked(chunk)
        let result = (preRollChunks.count, preRollByteCount)
        let overflowCb = (droppedNow > 0) ? onAudioQueueOverflow : nil
        sendLock.unlock()
        if droppedNow > 0 {
            overflowCb?(droppedNow)
        }
        return result
    }

    func setTestConnectionState(
        isActive: Bool,
        isSocketOpen: Bool,
        isNetworkReachable: Bool,
        reconnectAttempts: Int
    ) {
        sendLock.lock()
        self.isActive = isActive
        self.isSocketOpen = isSocketOpen
        self.isNetworkReachable = isNetworkReachable
        self.reconnectAttempts = reconnectAttempts
        sendLock.unlock()
    }

    private func startPathMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard let self = self else { return }
            _ = self.handleNetworkPathChanged(isReachable: path.status == .satisfied)
        }
        pathMonitor.start(queue: pathQueue)
    }

    private func connectWebSocket() {
        sendLock.lock()
        let active = isActive
        sendLock.unlock()
        guard active else { return }

        guard targetFormat != nil else {
            stop()
            onError?("Deepgram hedef ses formatı (16 kHz PCM) başlatılamadı.")
            return
        }

        sendLock.lock()
        let hostToUse = self.activeHost
        sendLock.unlock()

        guard let url = Self.buildListenURL(model: model, language: language, keyterms: keyterms, host: hostToUse) else {
            stop()
            onError?("Deepgram bağlantı adresi oluşturulamadı.")
            return
        }

        var request = URLRequest(url: url)
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 15.0
        request.networkServiceType = .responsiveData

        let task = urlSession.webSocketTask(with: request)
        task.priority = URLSessionTask.highPriority

        sendLock.lock()
        self.connectionGeneration &+= 1
        let expectedGen = self.connectionGeneration
        let oldTask = self.webSocketTask
        self.webSocketTask = task
        self.isSocketOpen = false
        self.inFlightSendCount = 0
        self.consecutivePingFailures = 0
        self.isConfigurePending = false
        self.inflightKeyterms = nil
        self.queuedKeyterms = nil
        self.activeConfiguredKeyterms = self.keyterms
        self.submittedAudioBytes = 0
        self.lastAudioSentAt = CFAbsoluteTimeGetCurrent()
        if oldTask != nil {
            // Yeniden bağlanmada 1.5 sn'lik bayat ses yığılmasını önle: en taze ~320 ms kalsın
            while self.preRollByteCount > Self.reconnectPreRollCapBytes && !self.preRollChunks.isEmpty {
                let dropped = self.preRollChunks.removeFirst()
                if !self.preRollEnqueuedAt.isEmpty { self.preRollEnqueuedAt.removeFirst() }
                self.preRollByteCount = max(0, self.preRollByteCount - dropped.count)
            }
        }
        sendLock.unlock()
        oldTask?.cancel(with: .goingAway, reason: nil)

        task.resume()
        let regionTag = (hostToUse == Self.euHost) ? "EU" : "Global"
        onStatusChange?("Dinleniyor • Deepgram \(regionTag) \(model.rawValue.uppercased())")
        receiveNextMessage(from: task, generation: expectedGen)
    }

    private func receiveNextMessage(from task: URLSessionWebSocketTask, generation: UInt64) {
        task.receive { [weak self] result in
            guard let self = self else { return }
            self.sendLock.lock()
            let active = self.isActive && (self.webSocketTask === task) && (self.connectionGeneration == generation)
            self.sendLock.unlock()
            guard active else { return }

            switch result {
            case .success(let message):
                self.sendLock.lock()
                let wasReconnecting = self.reconnectAttempts > 0
                if wasReconnecting { self.reconnectAttempts = 0 }
                let needsFlush = !self.isSocketOpen
                self.sendLock.unlock()

                if needsFlush {
                    self.handleSocketOpened(task)
                }
                if wasReconnecting {
                    self.onReconnected?()
                }
                switch message {
                case .string(let text):
                    self.parseDeepgramJSON(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.parseDeepgramJSON(text)
                    }
                @unknown default:
                    break
                }
                self.receiveNextMessage(from: task, generation: generation)

            case .failure(let error):
                let nsErr = error as NSError
                self.sendLock.lock()
                guard self.isActive, self.webSocketTask === task, self.connectionGeneration == generation else {
                    self.sendLock.unlock()
                    return
                }
                self.isSocketOpen = false
                let decision = Self.evaluateReconnectDecision(
                    errorCode: nsErr.code,
                    fallbackDescription: nsErr.localizedDescription,
                    isNetworkReachable: self.isNetworkReachable,
                    currentAttempts: self.reconnectAttempts
                )
                if case .retry(let nextAttempt, _, _, let isOffline, _) = decision {
                    self.reconnectAttempts = nextAttempt
                    if !isOffline && self.activeHost == Self.euHost {
                        // EU ucu zaman asimina veya kesintiye ugrarsa ilk hatada Global anycast ucuna gec ve sabitle
                        self.activeHost = Self.managementHost
                        self.preferredHost = Self.managementHost
                    }
                }
                self.sendLock.unlock()

                switch decision {
                case .fatalAuthError(let message):
                    let errorHandler = self.onError
                    self.stop()
                    errorHandler?(message)
                    return

                case .exhausted(let message):
                    let lostHandler = self.onConnectionLost
                    let errorHandler = self.onError
                    self.stop()
                    if let lostHandler {
                        lostHandler(message)
                    } else {
                        errorHandler?(message)
                    }
                    return

                case .retry(_, _, let backoff, _, let statusMessage):
                    self.onStatusChange?(statusMessage)
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.sendLock.lock()
                        let stillActive = self.isActive && self.connectionGeneration == generation
                        self.sendLock.unlock()
                        guard stillActive else { return }

                        self.reconnectWorkItem?.cancel()
                        let work = DispatchWorkItem { [weak self] in
                            guard let self = self else { return }
                            self.connectWebSocket()
                        }
                        self.reconnectWorkItem = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + backoff, execute: work)
                    }
                }
            }
        }
    }

    func parseDeepgramJSON(_ jsonString: String) {
        let parseStart = CFAbsoluteTimeGetCurrent()
        guard let data = jsonString.data(using: .utf8),
              let response = try? jsonDecoder.decode(DeepgramResponse.self, from: data) else {
            return
        }
        if response.type == "ConfigureSuccess" {
            sendLock.lock()
            if let confirmed = inflightKeyterms {
                activeConfiguredKeyterms = confirmed
            }
            isConfigurePending = false
            inflightKeyterms = nil
            let nextQueued = queuedKeyterms
            queuedKeyterms = nil
            sendLock.unlock()
            if let nextQueued {
                updateKeytermsMidStream(nextQueued)
            }
            return
        }
        if response.type == "ConfigureFailure" {
            sendLock.lock()
            isConfigurePending = false
            inflightKeyterms = nil
            queuedKeyterms = nil
            sendLock.unlock()
            return
        }
        let isFinalFlag = response.isFinal ?? false
        let speechFinalFlag = response.speechFinal ?? false
        lastIsFinal = isFinalFlag
        lastSpeechFinal = speechFinalFlag

        if let transcript = response.channel?.alternatives.first?.transcript,
           !transcript.isEmpty {
            let now = CFAbsoluteTimeGetCurrent()
            let segmentKey: String
            let hasExplicitAudioRange = (response.start != nil)
            if let startSec = response.start {
                let durSec = response.duration ?? 0.0
                segmentKey = "\(connectionGeneration)|\(String(format: "%.3f", startSec))|\(String(format: "%.3f", durSec))|\(transcript)"
            } else {
                segmentKey = "\(connectionGeneration)|notime|\(transcript)"
            }
            let isDuplicateFinal: Bool
            if isFinalFlag {
                if hasExplicitAudioRange {
                    // Farklı ses aralıklarında (farklı start/duration) aynı kelime tekrar okunduysa ASLA silme
                    isDuplicateFinal = (segmentKey == lastFinalSegmentKey)
                } else {
                    isDuplicateFinal = (segmentKey == lastFinalSegmentKey) && ((now - lastFinalEmittedAt) < 0.8)
                }
            } else {
                isDuplicateFinal = false
            }
            if !isDuplicateFinal {
                if isFinalFlag {
                    lastFinalSegmentKey = segmentKey
                    lastFinalEmittedAt = now
                }
                if !isFinalFlag, let startSec = response.start, let durSec = response.duration {
                    sendLock.lock()
                    let submittedSec = Double(submittedAudioBytes) / 32_000.0 // 16 kHz * 2 byte/sample
                    sendLock.unlock()
                    if submittedSec > 0 {
                        lastTranscriptCursorLatencyMs = max(0.0, (submittedSec - (startSec + durSec)) * 1000.0)
                    }
                }
                lastTranscriptParseMs = (now - parseStart) * 1000.0
                onTranscript?(transcript, isFinalFlag)
            }
        }
        if speechFinalFlag {
            speechFinalEventCount += 1
            onSpeechFinal?()
        }
    }

    private func startKeepAliveTimer() {
        keepAliveQueue.async { [weak self] in
            guard let self else { return }
            self.keepAliveTimer?.cancel()
            let timer = DispatchSource.makeTimerSource(queue: self.keepAliveQueue)
            timer.schedule(
                deadline: .now() + Self.keepAliveIntervalSeconds,
                repeating: Self.keepAliveIntervalSeconds,
                leeway: .milliseconds(200)
            )
            timer.setEventHandler { [weak self] in
                guard let self else { return }
                let now = CFAbsoluteTimeGetCurrent()
                self.sendLock.lock()
                let task = (self.isActive && self.isSocketOpen) ? self.webSocketTask : nil
                let gen = self.connectionGeneration
                let idleSeconds = now - self.lastAudioSentAt
                self.sendLock.unlock()
                guard let task else { return }

                // Deepgram KeepAlive: yalnızca aktif ses akışı >= 3.5 sn durduğunda gönderilir (sağlıklı akışı sendPing ile kesmez)
                _ = gen
                if idleSeconds >= 3.5 {
                    task.send(.string(#"{"type":"KeepAlive"}"#)) { _ in }
                }
            }
            self.keepAliveTimer = timer
            timer.resume()
        }
    }

}

private final class WebSocketDelegateBridge: NSObject, URLSessionWebSocketDelegate {
    var onDidOpen: ((URLSessionWebSocketTask) -> Void)?
    var onDidClose: ((URLSessionWebSocketTask, URLSessionWebSocketTask.CloseCode) -> Void)?

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        onDidOpen?(webSocketTask)
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        onDidClose?(webSocketTask, closeCode)
    }
}

private struct DeepgramResponse: Decodable {
    let type: String?
    let isFinal: Bool?
    let speechFinal: Bool?
    let start: Double?
    let duration: Double?
    let channel: Channel?

    enum CodingKeys: String, CodingKey {
        case type
        case isFinal = "is_final"
        case speechFinal = "speech_final"
        case start
        case duration
        case channel
    }

    struct Channel: Decodable {
        let alternatives: [Alternative]
    }

    struct Word: Decodable {
        let word: String
        let confidence: Double?
    }

    struct Alternative: Decodable {
        let transcript: String
        let confidence: Double?
        let words: [Word]?
    }
}
