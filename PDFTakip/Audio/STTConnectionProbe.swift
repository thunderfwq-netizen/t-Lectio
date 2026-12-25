import Foundation

/// Kullanıcı tarafından başlatılan bağlantı testi. Mikrofon verisini göndermez.
enum STTConnectionProbe {
    private enum ProbeError: Error {
        case invalidURL, invalidResponse, http(Int), timeout
    }

    private final class Completion: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Void, Error>?

        init(_ continuation: CheckedContinuation<Void, Error>) { self.continuation = continuation }

        func finish(_ error: Error?) {
            lock.lock()
            let pending = continuation
            continuation = nil
            lock.unlock()
            if let error { pending?.resume(throwing: error) }
            else { pending?.resume() }
        }
    }

    static func test(settings: AppSettings, apiKey: String, region: String) async -> String {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 12
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let start = Date()
        let engine = settings.sttEngine
        let language = settings.speechLanguage.rawValue.replacingOccurrences(of: "_", with: "-")
        let shortLanguage = String(language.prefix(2)).lowercased()
        do {
            switch engine {
            case .deepgramCloud:
                guard let url = DeepgramWebSocketService.buildListenURL(model: settings.deepgramModel, language: settings.speechLanguage, keyterms: []) else {
                    throw ProbeError.invalidURL
                }
                try await socket(session, url: url, header: "Authorization", value: "Token \(apiKey)")
            case .speechmatics:
                try await socket(session, address: "wss://eu2.rt.speechmatics.com/v2", header: "Authorization", value: "Bearer \(apiKey)")
            case .assemblyAI:
                try await socket(session, address: "wss://streaming.assemblyai.com/v3/ws?sample_rate=16000&encoding=pcm_s16le&format_turns=true", header: "Authorization", value: apiKey)
            case .elevenLabsScribe:
                try await socket(session, address: "wss://api.elevenlabs.io/v1/speech-to-text/realtime?model_id=scribe_v2_realtime&language_code=\(shortLanguage)&audio_format=pcm_16000", header: "xi-api-key", value: apiKey)
            case .gladia:
                var request = try makeRequest("https://api.gladia.io/v2/live", header: "x-gladia-key", value: apiKey)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "encoding": "wav/pcm", "sample_rate": 16000, "bit_depth": 16, "channels": 1,
                    "language_config": ["languages": [shortLanguage], "code_switching": false]
                ])
                let data = try await http(session, request)
                guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let address = json["url"] as? String, let url = URL(string: address), url.scheme == "wss" else {
                    throw ProbeError.invalidResponse
                }
                try await socket(session, url: url, header: nil, value: nil)
            case .googleCloudSTT:
                var request = try makeRequest("https://speech.googleapis.com/v1/speech:recognize", header: "X-Goog-Api-Key", value: apiKey)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                // Yarım saniye sentetik sessizlik; gerçek mikrofon sesi kullanılmaz.
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "config": ["encoding": "LINEAR16", "sampleRateHertz": 16000, "languageCode": language],
                    "audio": ["content": Data(count: 16000).base64EncodedString()]
                ])
                _ = try await http(session, request)
            case .azureSpeech:
                guard !region.isEmpty, region.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
                    throw ProbeError.invalidURL
                }
                var request = try makeRequest("https://\(region).stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1?language=\(language)", header: "Ocp-Apim-Subscription-Key", value: apiKey)
                request.httpMethod = "POST"
                request.setValue("audio/wav; codecs=audio/pcm; samplerate=16000", forHTTPHeaderField: "Content-Type")
                request.httpBody = silentWAV()
                _ = try await http(session, request)
            case .appleAnalyzer, .appleSpeech:
                return "Apple motoru bulut bağlantı testi gerektirmez."
            }
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            return "Bağlantı yanıt verdi (\(ms) ms). Mikrofonla canlı tanıma doğrulanmadı."
        } catch ProbeError.http(let code) {
            return "Bağlantı başarısız: HTTP \(code). Anahtar, yetki, kota ve bölgeyi kontrol edin."
        } catch ProbeError.timeout {
            return "Bağlantı zaman aşımına uğradı."
        } catch {
            // Hata ayrıntıları imzalı URL veya kimlik bilgisi içerebilir.
            return "Bağlantı doğrulanamadı. Ağ, API anahtarı ve motor ayarlarını kontrol edin."
        }
    }

    private static func makeRequest(_ address: String, header: String, value: String) throws -> URLRequest {
        guard let url = URL(string: address), url.scheme == "https" else { throw ProbeError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue(value, forHTTPHeaderField: header)
        return request
    }

    private static func http(_ session: URLSession, _ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ProbeError.invalidResponse }
        guard (200...299).contains(response.statusCode) else { throw ProbeError.http(response.statusCode) }
        return data
    }

    private static func socket(_ session: URLSession, address: String, header: String, value: String) async throws {
        guard let url = URL(string: address) else { throw ProbeError.invalidURL }
        try await socket(session, url: url, header: header, value: value)
    }

    private static func socket(_ session: URLSession, url: URL, header: String?, value: String?) async throws {
        guard url.scheme == "wss" else { throw ProbeError.invalidURL }
        var request = URLRequest(url: url)
        if let header, let value { request.setValue(value, forHTTPHeaderField: header) }
        let task = session.webSocketTask(with: request)
        task.resume()
        defer { task.cancel(with: .normalClosure, reason: nil) }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let completion = Completion(continuation)
            task.sendPing { error in completion.finish(error) }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 8) {
                completion.finish(ProbeError.timeout)
            }
        }
    }

    private static func silentWAV() -> Data {
        let size: UInt32 = 16000
        var data = Data("RIFF".utf8)
        func append<T: FixedWidthInteger>(_ value: T) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        append(UInt32(36) + size)
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(16000)); append(UInt32(32000)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: "data".utf8)
        append(size)
        data.append(Data(count: Int(size)))
        return data
    }
}
