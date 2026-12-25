import Foundation
import AVFAudio

/// Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech ve ElevenLabs Scribe
/// için ortak 16 kHz PCM16 ses akışı dönüştürücü ve canlı tanıma istemcisi.
final class CloudSTTStreamingService {
    private let audioQueue = DispatchQueue(label: "com.tlectio.cloudstt.audio", qos: .userInteractive)
    private let stateLock = NSLock()

    private var urlSession: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var audioConverter: AVAudioConverter?
    private var lastInputFormat: AVAudioFormat?

    private var activeEngine: STTEngineMode?
    private var activeAPIKey: String = ""
    private var activeRegion: String = "westeurope"
    private var activeLanguage: SpeechLanguage = .turkish
    private var isRunning: Bool = false
    private var isSocketReady: Bool = false

    private var pendingPCMBuffer = Data()
    private var chunkFlushTimer: DispatchSourceTimer?
    private var inFlightChunkRequest: Bool = false
    private var generation: UInt64 = 0
    private static let maxPendingPCMBytes = 16000 * 2 * 12

    private var onTranscript: ((String, Bool) -> Void)?
    private var onStatusChange: ((String) -> Void)?
    private var onError: ((String) -> Void)?
    private var onConnectionLost: ((String) -> Void)?

    private static let targetSampleRate: Double = 16000.0

    func start(
        engine: STTEngineMode,
        apiKey: String,
        region: String,
        language: SpeechLanguage,
        onTranscript: @escaping (String, Bool) -> Void,
        onStatusChange: @escaping (String) -> Void,
        onError: @escaping (String) -> Void,
        onConnectionLost: @escaping (String) -> Void
    ) {
        stop()

        stateLock.lock()
        self.activeEngine = engine
        self.activeAPIKey = apiKey
        self.activeRegion = region.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "westeurope" : region
        self.activeLanguage = language
        self.onTranscript = onTranscript
        self.onStatusChange = onStatusChange
        self.onError = onError
        self.onConnectionLost = onConnectionLost
        self.isRunning = true
        self.isSocketReady = false
        self.pendingPCMBuffer.removeAll(keepingCapacity: true)
        self.inFlightChunkRequest = false
        stateLock.unlock()

        onStatusChange("\(engine.shortDisplayName) bağlanıyor...")

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: config)
        self.urlSession = session

        switch engine {
        case .speechmatics:
            connectSpeechmatics(session: session, apiKey: apiKey, language: language)
        case .assemblyAI:
            connectAssemblyAI(session: session, apiKey: apiKey)
        case .gladia:
            connectGladia(session: session, apiKey: apiKey, language: language)
        case .elevenLabsScribe:
            connectElevenLabs(session: session, apiKey: apiKey, language: language)
        case .googleCloudSTT, .azureSpeech:
            startChunkedHTTPRecognition(engine: engine)
        case .appleAnalyzer, .appleSpeech, .deepgramCloud:
            onError("Bu motor CloudSTTStreamingService ile kullanılamaz.")
        }
    }

    func stop() {
        stateLock.lock()
        generation &+= 1
        isRunning = false
        isSocketReady = false
        pendingPCMBuffer.removeAll(keepingCapacity: false)
        inFlightChunkRequest = false
        stateLock.unlock()

        chunkFlushTimer?.cancel()
        chunkFlushTimer = nil

        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil

        urlSession?.invalidateAndCancel()
        urlSession = nil

        audioQueue.async { [weak self] in
            self?.audioConverter = nil
            self?.lastInputFormat = nil
        }
    }

    func sendAudioBuffer(_ buffer: AVAudioPCMBuffer, inputFormat: AVAudioFormat) {
        stateLock.lock()
        let expectedGeneration = generation
        stateLock.unlock()
        audioQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let running = self.isRunning && self.generation == expectedGeneration
            let engine = self.activeEngine
            let ready = self.isSocketReady
            self.stateLock.unlock()

            guard running, let engine else { return }
            guard let pcmData = self.convertTo16kMonoPCM16(buffer: buffer, inputFormat: inputFormat), !pcmData.isEmpty else {
                return
            }

            switch engine {
            case .googleCloudSTT, .azureSpeech:
                self.stateLock.lock()
                guard self.generation == expectedGeneration, self.isRunning else {
                    self.stateLock.unlock()
                    return
                }
                // Veri sessizce atılmaz; ağ yetişemediğinde görünür hata ve Apple yedeği.
                guard self.pendingPCMBuffer.count + pcmData.count <= Self.maxPendingPCMBytes else {
                    self.stateLock.unlock()
                    self.handleDisconnect("Ses tamponu doldu; ağ gecikmesi nedeniyle bulut akışı kesildi.", generation: expectedGeneration)
                    return
                }
                self.pendingPCMBuffer.append(pcmData)
                self.stateLock.unlock()

            case .elevenLabsScribe:
                guard ready, let ws = self.webSocketTask else { return }
                let payload: [String: Any] = [
                    "message_type": "input_audio_chunk",
                    "audio_base_64": pcmData.base64EncodedString(),
                    "commit": false,
                    "sample_rate": Int(Self.targetSampleRate)
                ]
                if let jsonData = try? JSONSerialization.data(withJSONObject: payload),
                   let jsonStr = String(data: jsonData, encoding: .utf8) {
                    ws.send(.string(jsonStr)) { [weak self] error in
                        if error != nil { self?.handleDisconnect("Bulut ses gönderimi başarısız.", generation: expectedGeneration) }
                    }
                }

            case .speechmatics, .assemblyAI, .gladia:
                guard ready, let ws = self.webSocketTask else { return }
                ws.send(.data(pcmData)) { [weak self] error in
                    if error != nil { self?.handleDisconnect("Bulut ses gönderimi başarısız.", generation: expectedGeneration) }
                }

            case .appleAnalyzer, .appleSpeech, .deepgramCloud:
                break
            }
        }
    }

    // MARK: - 1. Speechmatics Real-time WebSocket (EU)
    private func connectSpeechmatics(session: URLSession, apiKey: String, language: SpeechLanguage) {
        guard let url = URL(string: "wss://eu2.rt.speechmatics.com/v2") else {
            onError?("Speechmatics bağlantı adresi oluşturulamadı.")
            return
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let ws = session.webSocketTask(with: request)
        self.webSocketTask = ws
        ws.resume()

        let startMsg: [String: Any] = [
            "message": "StartRecognition",
            "audio_format": [
                "type": "raw",
                "encoding": "pcm_s16le",
                "sample_rate": Int(Self.targetSampleRate)
            ],
            "transcription_config": [
                "language": shortLanguageCode(language),
                "enable_partials": true,
                "operating_point": "enhanced",
                "max_delay": 1.2
            ]
        ]

        if let data = try? JSONSerialization.data(withJSONObject: startMsg),
           let str = String(data: data, encoding: .utf8) {
            ws.send(.string(str)) { [weak self] error in
                guard let self else { return }
                if let error {
                    self.handleDisconnect("Speechmatics bağlantısı kurulamadı: \(error.localizedDescription)")
                    return
                }
                self.stateLock.lock()
                self.isSocketReady = true
                self.stateLock.unlock()
                self.onStatusChange?("Dinleniyor (Speechmatics)...")
                self.receiveWebSocketLoop(ws: ws, engine: .speechmatics)
            }
        }
    }

    // MARK: - 2. AssemblyAI Realtime WebSocket (v3)
    private func connectAssemblyAI(session: URLSession, apiKey: String) {
        guard let url = URL(string: "wss://streaming.assemblyai.com/v3/ws?sample_rate=16000&encoding=pcm_s16le&format_turns=true") else {
            onError?("AssemblyAI bağlantı adresi oluşturulamadı.")
            return
        }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "Authorization")
        let ws = session.webSocketTask(with: request)
        self.webSocketTask = ws
        ws.resume()

        stateLock.lock()
        isSocketReady = true
        stateLock.unlock()
        onStatusChange?("Dinleniyor (AssemblyAI)...")
        receiveWebSocketLoop(ws: ws, engine: .assemblyAI)
    }

    // MARK: - 3. Gladia Solaria Live V2 (HTTP Init -> WebSocket)
    private func connectGladia(session: URLSession, apiKey: String, language: SpeechLanguage) {
        guard let initURL = URL(string: "https://api.gladia.io/v2/live") else {
            onError?("Gladia bağlantı adresi oluşturulamadı.")
            return
        }
        var request = URLRequest(url: initURL)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-gladia-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "encoding": "wav/pcm",
            "sample_rate": Int(Self.targetSampleRate),
            "bit_depth": 16,
            "channels": 1,
            "language_config": [
                "languages": [shortLanguageCode(language)],
                "code_switching": false
            ]
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            self.stateLock.lock()
            let running = self.isRunning
            self.stateLock.unlock()
            guard running else { return }

            if let error {
                self.handleDisconnect("Gladia oturumu başlatılamadı: \(error.localizedDescription)")
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.handleDisconnect(Self.friendlyHTTPError(provider: "Gladia", statusCode: http.statusCode))
                return
            }
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let wsURLStr = json["url"] as? String,
                  let wsURL = URL(string: wsURLStr) else {
                self.handleDisconnect("Gladia canlı oturum adresi alınamadı.")
                return
            }

            let ws = session.webSocketTask(with: wsURL)
            self.webSocketTask = ws
            ws.resume()
            self.stateLock.lock()
            self.isSocketReady = true
            self.stateLock.unlock()
            self.onStatusChange?("Dinleniyor (Gladia)...")
            self.receiveWebSocketLoop(ws: ws, engine: .gladia)
        }.resume()
    }

    // MARK: - 4. ElevenLabs Scribe Realtime WebSocket
    private func connectElevenLabs(session: URLSession, apiKey: String, language: SpeechLanguage) {
        let langCode = shortLanguageCode(language)
        guard let url = URL(string: "wss://api.elevenlabs.io/v1/speech-to-text/realtime?model_id=scribe_v2_realtime&language_code=\(langCode)&audio_format=pcm_16000") else {
            onError?("ElevenLabs bağlantı adresi oluşturulamadı.")
            return
        }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        let ws = session.webSocketTask(with: request)
        self.webSocketTask = ws
        ws.resume()

        stateLock.lock()
        isSocketReady = true
        stateLock.unlock()
        onStatusChange?("Dinleniyor (ElevenLabs Scribe)...")
        receiveWebSocketLoop(ws: ws, engine: .elevenLabsScribe)
    }

    // MARK: - 5 & 6. Google Cloud STT & Azure AI Speech (Kısa Aralıklı Canlı Akış)
    private func startChunkedHTTPRecognition(engine: STTEngineMode) {
        stateLock.lock()
        isSocketReady = true
        stateLock.unlock()
        onStatusChange?("Dinleniyor (\(engine.shortDisplayName))...")

        let timer = DispatchSource.makeTimerSource(queue: audioQueue)
        timer.schedule(deadline: .now() + 2.2, repeating: 2.2)
        timer.setEventHandler { [weak self] in
            self?.flushChunkedHTTPBuffer()
        }
        self.chunkFlushTimer = timer
        timer.resume()
    }

    private func flushChunkedHTTPBuffer() {
        stateLock.lock()
        guard isRunning, !inFlightChunkRequest, let engine = activeEngine else {
            stateLock.unlock()
            return
        }
        // En az 0.6 saniyelik ses birikmiş olsun (16000 * 2 * 0.6 = 19200 byte)
        guard pendingPCMBuffer.count >= 19200 else {
            stateLock.unlock()
            return
        }
        let pcmChunk = pendingPCMBuffer
        pendingPCMBuffer.removeAll(keepingCapacity: true)
        inFlightChunkRequest = true
        let apiKey = activeAPIKey
        let region = activeRegion
        let language = activeLanguage
        let expectedGeneration = generation
        stateLock.unlock()

        guard let session = urlSession else {
            stateLock.lock()
            inFlightChunkRequest = false
            stateLock.unlock()
            return
        }

        switch engine {
        case .googleCloudSTT:
            sendGoogleCloudChunk(session: session, pcm: pcmChunk, apiKey: apiKey, language: language, generation: expectedGeneration)
        case .azureSpeech:
            sendAzureSpeechChunk(session: session, pcm: pcmChunk, apiKey: apiKey, region: region, language: language, generation: expectedGeneration)
        default:
            stateLock.lock()
            inFlightChunkRequest = false
            stateLock.unlock()
        }
    }

    private func sendGoogleCloudChunk(session: URLSession, pcm: Data, apiKey: String, language: SpeechLanguage, generation: UInt64) {
        guard let url = URL(string: "https://speech.googleapis.com/v1/speech:recognize") else {
            finishChunkRequest(generation: generation)
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "config": [
                "encoding": "LINEAR16",
                "sampleRateHertz": Int(Self.targetSampleRate),
                "languageCode": language.rawValue.replacingOccurrences(of: "_", with: "-")
            ],
            "audio": [
                "content": pcm.base64EncodedString()
            ]
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            guard self.isCurrent(generation) else { return }
            defer { self.finishChunkRequest(generation: generation) }
            if error != nil {
                self.handleDisconnect("Google Cloud STT isteği başarısız.", generation: generation)
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.handleDisconnect(Self.friendlyHTTPError(provider: "Google Cloud STT", statusCode: http.statusCode), generation: generation)
                return
            }
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]] else {
                return
            }
            let combined = results.compactMap { result -> String? in
                guard let alts = result["alternatives"] as? [[String: Any]] else { return nil }
                return alts.first?["transcript"] as? String
            }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)

            if !combined.isEmpty {
                self.onTranscript?(combined, true)
            }
        }.resume()
    }

    private func sendAzureSpeechChunk(session: URLSession, pcm: Data, apiKey: String, region: String, language: SpeechLanguage, generation: UInt64) {
        let langTag = language.rawValue.replacingOccurrences(of: "_", with: "-")
        guard !region.isEmpty, region.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
              let url = URL(string: "https://\(region).stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1?language=\(langTag)") else {
            finishChunkRequest(generation: generation)
            handleDisconnect("Azure bölgesi geçersiz.", generation: generation)
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        request.setValue("audio/wav; codecs=audio/pcm; samplerate=16000", forHTTPHeaderField: "Content-Type")
        request.httpBody = wrapPCM16InWAV(pcmData: pcm, sampleRate: UInt32(Self.targetSampleRate))

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            guard self.isCurrent(generation) else { return }
            defer { self.finishChunkRequest(generation: generation) }
            if error != nil {
                self.handleDisconnect("Azure AI Speech isteği başarısız.", generation: generation)
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.handleDisconnect(Self.friendlyHTTPError(provider: "Azure AI Speech", statusCode: http.statusCode), generation: generation)
                return
            }
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let text = json["DisplayText"] as? String else {
                return
            }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                self.onTranscript?(trimmed, true)
            }
        }.resume()
    }

    private func finishChunkRequest(generation: UInt64) {
        stateLock.lock()
        if self.generation == generation { inFlightChunkRequest = false }
        stateLock.unlock()
    }

    // MARK: - WebSocket Alım Döngüsü & JSON Ayrıştırıcılar
    private func receiveWebSocketLoop(ws: URLSessionWebSocketTask, engine: STTEngineMode) {
        ws.receive { [weak self] result in
            guard let self else { return }
            self.stateLock.lock()
            let running = self.isRunning
            self.stateLock.unlock()
            guard running else { return }

            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.parseWebSocketJSON(text, engine: engine)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.parseWebSocketJSON(text, engine: engine)
                    }
                @unknown default:
                    break
                }
                self.receiveWebSocketLoop(ws: ws, engine: engine)

            case .failure(let error):
                self.handleDisconnect("\(engine.shortDisplayName) bağlantısı kesildi: \(error.localizedDescription)")
            }
        }
    }

    private func parseWebSocketJSON(_ text: String, engine: STTEngineMode) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        switch engine {
        case .speechmatics:
            let msgType = json["message"] as? String ?? ""
            if msgType == "AddPartialTranscript" || msgType == "AddTranscript" {
                if let metadata = json["metadata"] as? [String: Any],
                   let transcript = metadata["transcript"] as? String {
                    let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        onTranscript?(trimmed, msgType == "AddTranscript")
                    }
                }
            } else if msgType == "Error" {
                let reason = (json["reason"] as? String) ?? "Speechmatics hata döndürdü."
                handleDisconnect(reason)
            }

        case .assemblyAI:
            if let transcript = json["transcript"] as? String {
                let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                let isFinal = (json["end_of_turn"] as? Bool) ?? false
                if !trimmed.isEmpty {
                    onTranscript?(trimmed, isFinal)
                }
            } else if let err = json["error"] as? String {
                handleDisconnect("AssemblyAI hatası: \(err)")
            }

        case .gladia:
            let type = json["type"] as? String ?? ""
            if type == "transcript",
               let payload = json["data"] as? [String: Any],
               let utterance = payload["utterance"] as? [String: Any],
               let transcript = utterance["text"] as? String {
                let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                let isFinal = (payload["is_final"] as? Bool) ?? false
                if !trimmed.isEmpty {
                    onTranscript?(trimmed, isFinal)
                }
            }

        case .elevenLabsScribe:
            let msgType = json["message_type"] as? String ?? ""
            if msgType == "partial_transcript" || msgType == "committed_transcript" {
                if let transcript = json["text"] as? String {
                    let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        onTranscript?(trimmed, msgType == "committed_transcript")
                    }
                }
            } else if msgType == "error" || msgType == "auth_error" {
                let err = (json["error"] as? String) ?? "ElevenLabs Scribe doğrulama hatası."
                handleDisconnect(err)
            }

        default:
            break
        }
    }

    private func isCurrent(_ expected: UInt64) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return isRunning && generation == expected
    }

    private func handleDisconnect(_ reason: String, generation expected: UInt64? = nil) {
        stateLock.lock()
        if let expected, generation != expected {
            stateLock.unlock()
            return
        }
        let wasRunning = isRunning
        isRunning = false
        isSocketReady = false
        stateLock.unlock()

        guard wasRunning else { return }
        onConnectionLost?(reason)
    }

    // MARK: - Ses Dönüştürme Yardımcıları
    private func shortLanguageCode(_ language: SpeechLanguage) -> String {
        String(language.rawValue.prefix(2)).lowercased()
    }

    private func convertTo16kMonoPCM16(buffer: AVAudioPCMBuffer, inputFormat: AVAudioFormat) -> Data? {
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: Self.targetSampleRate,
            channels: 1,
            interleaved: true
        ) else {
            return nil
        }

        if audioConverter == nil || lastInputFormat != inputFormat {
            audioConverter = AVAudioConverter(from: inputFormat, to: targetFormat)
            lastInputFormat = inputFormat
        }
        guard let converter = audioConverter else { return nil }

        let ratio = Self.targetSampleRate / max(1.0, inputFormat.sampleRate)
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
            return nil
        }

        var didSupply = false
        var error: NSError?
        converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if didSupply {
                outStatus.pointee = .noDataNow
                return nil
            }
            didSupply = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard error == nil, outBuffer.frameLength > 0, let int16Ptr = outBuffer.int16ChannelData else {
            return nil
        }
        let byteCount = Int(outBuffer.frameLength) * MemoryLayout<Int16>.size
        return Data(bytes: int16Ptr[0], count: byteCount)
    }

    private func wrapPCM16InWAV(pcmData: Data, sampleRate: UInt32) -> Data {
        var header = Data()
        let dataSize = UInt32(pcmData.count)
        let riffSize = dataSize + 36
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)

        header.append("RIFF".data(using: .ascii)!)
        header.append(withUnsafeBytes(of: riffSize.littleEndian) { Data($0) })
        header.append("WAVE".data(using: .ascii)!)
        header.append("fmt ".data(using: .ascii)!)
        header.append(withUnsafeBytes(of: UInt32(16).littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: UInt16(1).littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: channels.littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: sampleRate.littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: byteRate.littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: blockAlign.littleEndian) { Data($0) })
        header.append(withUnsafeBytes(of: bitsPerSample.littleEndian) { Data($0) })
        header.append("data".data(using: .ascii)!)
        header.append(withUnsafeBytes(of: dataSize.littleEndian) { Data($0) })
        header.append(pcmData)
        return header
    }

    private static func friendlyHTTPError(provider: String, statusCode: Int) -> String {
        switch statusCode {
        case 401, 403:
            return "\(provider) API anahtarı geçersiz veya yetkisiz (HTTP \(statusCode)). Ayarlar > Bağlantılar bölümünden anahtarınızı kontrol edin."
        case 429:
            return "\(provider) ücretsiz kota veya hız sınırına ulaşıldı (HTTP 429). Dilerseniz Apple Cihaz İçi motora geçebilirsiniz."
        case 500...599:
            return "\(provider) sunucusunda geçici bir sorun var (HTTP \(statusCode)). Yedek Apple motoruna geçiliyor."
        default:
            return "\(provider) bağlantısı kurulamadı (HTTP \(statusCode)). İnternet bağlantınızı ve ayarlarınızı kontrol edin."
        }
    }
}
