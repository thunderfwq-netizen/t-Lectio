import Foundation
import AVFAudio
import Network

/// AVAudioEngine'den gelen ham ses tamponlarını 16kHz Int16 PCM'e dönüştürüp
/// 40 ms paketleme, pre-roll tamponu, tekrar kullanılabilir URLSession (EU uç noktası + ön ısıtma)
/// ve NWPathMonitor anlık ağ takibi ile Deepgram'a düşük gecikmeli aktaran Pro motor.
final class DeepgramWebSocketService {
    static let euHost = "api.eu.deepgram.com"
    static let batchThresholdBytes = 640   // 20 ms @ 16 kHz Int16 mono (320 örnek x 2 byte — düşük gecikme)
    static let maxPreRollBytes = 48_000    // ~1.5 sn pre-roll ses tamponu
    static let silenceFinalizeDelaySeconds: CFAbsoluteTime = 0.22
    static let minFinalizeIntervalSeconds: CFAbsoluteTime = 0.80

    private let sendLock = NSLock()
    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "com.tlectio.deepgram.netpath", qos: .utility)

    private let delegateBridge: WebSocketDelegateBridge
    private let urlSession: URLSession
    private var webSocketTask: URLSessionWebSocketTask?
    private var audioConverter: AVAudioConverter?
    private var sourceFormat: AVAudioFormat?
    private var reusablePCMBuffer: AVAudioPCMBuffer?
    private var keepAliveTimer: Timer?
    private var missedPingCount = 0

    private var pendingBatchData = Data()
    private var preRollChunks: [Data] = []
    private var preRollByteCount = 0
    private var isSocketOpen = false
    private var isNetworkReachable = true
    private var lastPrewarmTime: CFAbsoluteTime = 0
    private var speechActiveForFinalize = false
    private var awaitingFinalTranscript = false
    private var speechEndedAt: CFAbsoluteTime = 0
    private var lastFinalizeSentAt: CFAbsoluteTime = 0
    private var finalizeNoiseFloor: Float = 0.006

    private var isActive = false
    private var reconnectAttempts = 0
    private let maxReconnectAttempts = 5
    private let offlineMaxReconnectAttempts = 1
    private let backoffSchedule: [TimeInterval] = [0.4, 1.0, 2.0, 4.0, 6.0]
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

    private let targetFormat: AVAudioFormat? = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16_000,
        channels: 1,
        interleaved: true
    )

    static var prewarmURL: URL? {
        URL(string: "https://\(euHost)/v1/listen")
    }

    init() {
        pendingBatchData.reserveCapacity(Self.batchThresholdBytes * 2)

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 6.0
        config.timeoutIntervalForResource = 300.0
        config.multipathServiceType = .interactive
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true

        let bridge = WebSocketDelegateBridge()
        self.delegateBridge = bridge
        self.urlSession = URLSession(configuration: config, delegate: bridge, delegateQueue: nil)
        bridge.onDidOpen = { [weak self] task in
            self?.handleSocketOpened(task)
        }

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
        keyterms: [String]
    ) -> URL? {
        guard var components = URLComponents(string: "wss://\(euHost)/v1/listen") else {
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
            URLQueryItem(name: "no_delay", value: "true"),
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
        self.keyterms = Array(keyterms.prefix(45))
        self.onTranscript = onTranscript
        self.onStatusChange = onStatusChange
        self.onError = onError
        self.onReconnected = onReconnected
        self.onConnectionLost = onConnectionLost

        sendLock.lock()
        self.isActive = true
        self.isSocketOpen = false
        self.reconnectAttempts = 0
        self.pendingBatchData.removeAll(keepingCapacity: true)
        self.preRollChunks.removeAll(keepingCapacity: true)
        self.preRollByteCount = 0
        self.speechActiveForFinalize = false
        self.awaitingFinalTranscript = false
        self.speechEndedAt = 0
        self.lastFinalizeSentAt = 0
        self.finalizeNoiseFloor = 0.006
        sendLock.unlock()

        connectWebSocket()
        startKeepAliveTimer()
    }

    func stop() {
        sendLock.lock()
        isActive = false
        isSocketOpen = false
        let task = webSocketTask
        webSocketTask = nil
        audioConverter = nil
        sourceFormat = nil
        pendingBatchData.removeAll(keepingCapacity: true)
        preRollChunks.removeAll(keepingCapacity: true)
        preRollByteCount = 0
        speechActiveForFinalize = false
        awaitingFinalTranscript = false
        speechEndedAt = 0
        lastFinalizeSentAt = 0
        finalizeNoiseFloor = 0.006
        sendLock.unlock()

        let cleanupMainResources = { [weak self] in
            self?.reconnectWorkItem?.cancel()
            self?.reconnectWorkItem = nil
            self?.keepAliveTimer?.invalidate()
            self?.keepAliveTimer = nil
        }
        if Thread.isMainThread {
            cleanupMainResources()
        } else {
            DispatchQueue.main.async(execute: cleanupMainResources)
        }

        task?.cancel(with: .normalClosure, reason: nil)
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
        var absSum: Int64 = 0
        for sample in sampleBuffer {
            absSum += abs(Int64(sample))
        }
        let chunkLevel: Float = sampleBuffer.isEmpty
            ? 0.0
            : Float(Double(absSum) / Double(sampleBuffer.count)) / 32768.0
        let now = CFAbsoluteTimeGetCurrent()

        sendLock.lock()
        guard isActive else {
            sendLock.unlock()
            return
        }

        // Konuşma -> 220 ms ani sessizlik geçişinde tek seferlik Deepgram Finalize boşaltması
        if chunkLevel < finalizeNoiseFloor {
            finalizeNoiseFloor += (chunkLevel - finalizeNoiseFloor) * 0.15
        } else if chunkLevel <= finalizeNoiseFloor * 2.2 {
            finalizeNoiseFloor += (chunkLevel - finalizeNoiseFloor) * 0.01
        }
        finalizeNoiseFloor = max(0.002, min(0.030, finalizeNoiseFloor))
        let speechThreshold = max(0.012, finalizeNoiseFloor * 2.6)

        var shouldSendFinalize = false
        if chunkLevel >= speechThreshold {
            speechActiveForFinalize = true
            awaitingFinalTranscript = true
            speechEndedAt = 0
        } else if speechActiveForFinalize {
            if speechEndedAt == 0 {
                speechEndedAt = now
            } else if now - speechEndedAt >= Self.silenceFinalizeDelaySeconds {
                speechActiveForFinalize = false
                speechEndedAt = 0
                if awaitingFinalTranscript,
                   isSocketOpen,
                   now - lastFinalizeSentAt >= Self.minFinalizeIntervalSeconds {
                    lastFinalizeSentAt = now
                    awaitingFinalTranscript = false
                    shouldSendFinalize = true
                }
            }
        }

        pendingBatchData.append(sampleBuffer)
        let readyChunk: Data?
        if pendingBatchData.count >= Self.batchThresholdBytes {
            readyChunk = pendingBatchData
            pendingBatchData.removeAll(keepingCapacity: true)
        } else {
            readyChunk = nil
        }

        let activeTask = isSocketOpen ? webSocketTask : nil
        if let chunk = readyChunk, activeTask == nil {
            enqueuePreRollLocked(chunk)
        }
        sendLock.unlock()

        if let chunk = readyChunk, let task = activeTask {
            task.send(.data(chunk)) { _ in }
        }
        if shouldSendFinalize, let task = activeTask {
            task.send(.string(#"{"type":"Finalize"}"#)) { _ in }
        }
    }

    private func enqueuePreRollLocked(_ chunk: Data) {
        preRollChunks.append(chunk)
        preRollByteCount += chunk.count
        while preRollByteCount > Self.maxPreRollBytes && !preRollChunks.isEmpty {
            let dropped = preRollChunks.removeFirst()
            preRollByteCount -= dropped.count
        }
    }

    private func handleSocketOpened(_ openedTask: URLSessionWebSocketTask) {
        sendLock.lock()
        guard isActive, webSocketTask === openedTask else {
            sendLock.unlock()
            return
        }
        isSocketOpen = true
        var queued = preRollChunks
        preRollChunks.removeAll(keepingCapacity: true)
        preRollByteCount = 0
        if !pendingBatchData.isEmpty {
            queued.append(pendingBatchData)
            pendingBatchData.removeAll(keepingCapacity: true)
        }
        sendLock.unlock()

        for chunk in queued {
            openedTask.send(.data(chunk)) { _ in }
        }
    }

    private func startPathMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard let self = self else { return }
            let reachable = (path.status == .satisfied)

            self.sendLock.lock()
            let wasReachable = self.isNetworkReachable
            self.isNetworkReachable = reachable
            let shouldReconnectNow = reachable && self.isActive && !self.isSocketOpen && (!wasReachable || self.reconnectAttempts > 0)
            self.sendLock.unlock()

            if shouldReconnectNow {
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

        guard let url = Self.buildListenURL(model: model, language: language, keyterms: keyterms) else {
            stop()
            onError?("Deepgram bağlantı adresi oluşturulamadı.")
            return
        }

        var request = URLRequest(url: url)
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 6.0
        request.networkServiceType = .responsiveData

        let task = urlSession.webSocketTask(with: request)

        sendLock.lock()
        let oldTask = self.webSocketTask
        self.webSocketTask = task
        self.isSocketOpen = false
        sendLock.unlock()
        oldTask?.cancel(with: .goingAway, reason: nil)

        task.resume()
        onStatusChange?("Dinleniyor • Deepgram EU \(model.rawValue.uppercased())")
        receiveNextMessage(from: task)
    }

    private func receiveNextMessage(from task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            guard let self = self else { return }
            self.sendLock.lock()
            let active = self.isActive && (self.webSocketTask === task)
            self.sendLock.unlock()
            guard active else { return }

            switch result {
            case .success(let message):
                self.sendLock.lock()
                self.missedPingCount = 0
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
                self.receiveNextMessage(from: task)

            case .failure(let error):
                let nsErr = error as NSError
                if nsErr.code == -1011 || nsErr.code == 401 || nsErr.code == 402 || nsErr.code == 403 {
                    let errorHandler = self.onError
                    self.stop()
                    errorHandler?(Self.localizedErrorMessage(code: nsErr.code, fallback: nsErr.localizedDescription))
                    return
                }

                self.sendLock.lock()
                guard self.isActive, self.webSocketTask === task else {
                    self.sendLock.unlock()
                    return
                }
                self.isSocketOpen = false
                let offline = !self.isNetworkReachable || nsErr.code == NSURLErrorNotConnectedToInternet
                let attemptLimit = offline ? self.offlineMaxReconnectAttempts : self.maxReconnectAttempts
                let reachedMax = self.reconnectAttempts >= attemptLimit
                if !reachedMax {
                    self.reconnectAttempts += 1
                }
                let attempt = self.reconnectAttempts
                self.sendLock.unlock()

                if reachedMax {
                    let reason = Self.localizedErrorMessage(code: nsErr.code, fallback: nsErr.localizedDescription)
                    let message = "Deepgram bağlantısı kurulamadı: \(reason)"
                    let lostHandler = self.onConnectionLost
                    let errorHandler = self.onError
                    self.stop()
                    if let lostHandler {
                        lostHandler(message)
                    } else {
                        errorHandler?(message)
                    }
                    return
                }

                let backoff: TimeInterval = offline
                    ? 1.2
                    : self.backoffSchedule[min(attempt - 1, self.backoffSchedule.count - 1)]
                let netHint = offline ? "İnternet kontrol ediliyor" : "Deepgram EU yeniden bağlanıyor"
                let backoffLabel = backoff < 1.0 ? String(format: "%.1f sn", backoff) : "\(Int(backoff.rounded())) sn"
                self.onStatusChange?("\(netHint) (\(attempt)/\(attemptLimit) • \(backoffLabel))...")

                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.sendLock.lock()
                    let stillActive = self.isActive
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

    static func decodeTranscriptEvent(from jsonString: String) -> (transcript: String, isFinal: Bool, isBoundary: Bool)? {
        guard let data = jsonString.data(using: .utf8),
              let response = try? JSONDecoder().decode(DeepgramResponse.self, from: data) else {
            return nil
        }
        let isFinal = (response.isFinal ?? false) || (response.speechFinal ?? false) || (response.fromFinalize ?? false)
        let transcript = response.channel?.alternatives.first?.transcript ?? ""
        return (transcript, isFinal, isFinal)
    }

    private func parseDeepgramJSON(_ jsonString: String) {
        guard let event = Self.decodeTranscriptEvent(from: jsonString) else {
            return
        }
        if event.isBoundary {
            sendLock.lock()
            awaitingFinalTranscript = false
            sendLock.unlock()
        }
        guard !event.transcript.isEmpty else {
            return
        }
        onTranscript?(event.transcript, event.isFinal)
    }

    private func startKeepAliveTimer() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.sendLock.lock()
            let active = self.isActive
            self.missedPingCount = 0
            self.sendLock.unlock()
            guard active else { return }
            self.keepAliveTimer?.invalidate()
            self.keepAliveTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.sendLock.lock()
                guard self.isActive, self.isSocketOpen, let task = self.webSocketTask else {
                    self.sendLock.unlock()
                    return
                }
                self.missedPingCount += 1
                let staleSocket = self.missedPingCount >= 3
                self.sendLock.unlock()

                if staleSocket {
                    // Yarı-açık (zombie) TCP soketini zorla kapat → anında reconnect/fallback tetikle
                    task.cancel(with: .abnormalClosure, reason: nil)
                    return
                }

                task.send(.string(#"{"type":"KeepAlive"}"#)) { [weak self] error in
                    if error != nil {
                        self?.sendLock.lock()
                        let stillSame = (self?.webSocketTask === task)
                        self?.sendLock.unlock()
                        if stillSame {
                            task.cancel(with: .abnormalClosure, reason: nil)
                        }
                    }
                }
                task.sendPing { [weak self] error in
                    guard let self else { return }
                    self.sendLock.lock()
                    let stillSame = (self.webSocketTask === task)
                    if error == nil && stillSame {
                        self.missedPingCount = 0
                    }
                    self.sendLock.unlock()
                    if error != nil && stillSame {
                        task.cancel(with: .abnormalClosure, reason: nil)
                    }
                }
            }
            if let timer = self.keepAliveTimer {
                RunLoop.main.add(timer, forMode: .common)
            }
        }
    }
}

private final class WebSocketDelegateBridge: NSObject, URLSessionWebSocketDelegate {
    var onDidOpen: ((URLSessionWebSocketTask) -> Void)?

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        onDidOpen?(webSocketTask)
    }
}

private struct DeepgramResponse: Decodable {
    let isFinal: Bool?
    let speechFinal: Bool?
    let fromFinalize: Bool?
    let channel: Channel?

    enum CodingKeys: String, CodingKey {
        case isFinal = "is_final"
        case speechFinal = "speech_final"
        case fromFinalize = "from_finalize"
        case channel
    }

    struct Channel: Decodable {
        let alternatives: [Alternative]
    }

    struct Alternative: Decodable {
        let transcript: String
    }
}
