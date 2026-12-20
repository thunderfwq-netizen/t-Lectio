import Foundation
import OSLog

enum AIWordMeaningError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case networkFailed(String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Yapay zeka anlamı için Ayarlar ekranından ücretsiz Gemini API anahtarınızı ekleyin (aistudio.google.com)."
        case .invalidURL:
            return "API adresi oluşturulamadı."
        case .networkFailed(let msg):
            return "Yapay zeka yanıtı alınamadı: \(msg)"
        case .emptyResponse:
            return "Yapay zekadan boş yanıt döndü."
        }
    }
}

/// Seçilen kelimenin kitapta geçtiği cümle bağlamına göre güncel ücretsiz Gemini Flash modelleriyle
/// Türkçe anlam, edebi kullanım ve eş anlamlılarını üretir (otomatik model yedeklemeli).
private struct CachedAIExplanation: Codable {
    let text: String
    let timestamp: Date
}

actor AIWordMeaningService {
    private static let logger = Logger(subsystem: "com.tlectio.app", category: "AIWordMeaning")
    private let urlSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12.0
        cfg.timeoutIntervalForResource = 25.0
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg)
    }()
    private static let modelCandidates: [String] = [
        "gemini-3.5-flash-lite",
        "gemini-3.1-flash-lite",
        "gemini-3.8-flash",
        "gemini-4-hydrogen",
        "gemini-3.6-flash"
    ]

    private var cachedWorkingModel: String?
    private var explanationCache: [String: CachedAIExplanation] = [:]
    private var cacheLoaded = false
    private var inFlightTasks: [String: Task<String, Error>] = [:]
    private let maxCacheEntries = 500

    private static func cacheFileURL() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("ai_word_cache.json")
    }

    private func loadCacheIfNeeded() {
        guard !cacheLoaded else { return }
        cacheLoaded = true
        if let data = try? Data(contentsOf: Self.cacheFileURL()),
           let decoded = try? JSONDecoder().decode([String: CachedAIExplanation].self, from: data) {
            explanationCache = decoded
        }
    }

    private func saveCache() {
        if explanationCache.count > maxCacheEntries {
            let kept = explanationCache.sorted { $0.value.timestamp > $1.value.timestamp }.prefix(maxCacheEntries)
            explanationCache = Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })
        }
        if let data = try? JSONEncoder().encode(explanationCache) {
            var url = Self.cacheFileURL()
            try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var rv = URLResourceValues()
            rv.isExcludedFromBackup = true
            try? url.setResourceValues(rv)
        }
    }

    private func cacheKey(word: String, sentence: String) -> String {
        let normWord = TextNormalizer.normalizeWord(word)
        let normSent = String(sentence.prefix(90)).lowercased()
        return "\(normWord)|\(normSent)"
    }

    func explainWord(_ word: String, inSentence sentence: String) async throws -> String {
        loadCacheIfNeeded()
        let key = cacheKey(word: word, sentence: sentence)
        if let hit = explanationCache[key] {
            explanationCache[key] = CachedAIExplanation(text: hit.text, timestamp: Date())
            return hit.text
        }
        if let existing = inFlightTasks[key] {
            return try await existing.value
        }

        let task = Task<String, Error> {
            try await self.fetchWordExplanation(word: word, sentence: sentence, cacheKey: key)
        }
        inFlightTasks[key] = task
        defer { inFlightTasks[key] = nil }
        return try await task.value
    }

    private func fetchWordExplanation(word: String, sentence: String, cacheKey: String) async throws -> String {
        guard let apiKey = KeychainHelper.loadGeminiAPIKey(), !apiKey.isEmpty else {
            throw AIWordMeaningError.missingAPIKey
        }

        let prompt = """
        Sen bir Türk dili ve edebiyatı öğretmenisin. Aşağıdaki kelimenin verilen cümledeki anlamını kısa, anlaşılır ve öğrenci dostu şekilde Türkçe açıkla.
        Kelime: "\(word)"
        Geçtiği cümle: "\(sentence)"

        Yanıtı tam olarak şu 3 kısa satırda ver (fazla uzatma):
        • Anlamı: ...
        • Bu cümledeki kullanımı: ...
        • Eş anlamlıları: ...
        """

        let body: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.3,
                "maxOutputTokens": 260
            ]
        ]
        let jsonBody = try JSONSerialization.data(withJSONObject: body)

        // Önce daha önce başarılı olan modeli dene, yoksa güncel ücretsiz modelleri sırayla dene
        var modelsToTry = Self.modelCandidates
        if let cached = cachedWorkingModel, let idx = modelsToTry.firstIndex(of: cached) {
            modelsToTry.remove(at: idx)
            modelsToTry.insert(cached, at: 0)
        }

        var lastError: Error = AIWordMeaningError.emptyResponse

        for model in modelsToTry {
            try Task.checkCancellation()
            let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
            guard let url = URL(string: endpoint) else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.timeoutInterval = 15
            request.httpBody = jsonBody

            do {
                let (data, response) = try await urlSession.data(for: request)
                guard let http = response as? HTTPURLResponse else { continue }

                if (200...299).contains(http.statusCode) {
                    if let decoded = try? JSONDecoder().decode(GeminiGenerateResponse.self, from: data),
                       let text = decoded.candidates?.first?.content?.parts?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !text.isEmpty {
                        cachedWorkingModel = model
                        explanationCache[cacheKey] = CachedAIExplanation(text: text, timestamp: Date())
                        saveCache()
                        return text
                    }
                    lastError = AIWordMeaningError.emptyResponse
                    continue
                }

                // 404 (model bu hesapta yok) veya 429 (kota) durumunda sıradaki ücretsiz modele geç
                if http.statusCode == 404 {
                    lastError = AIWordMeaningError.networkFailed("Seçili yapay zeka modeli şu an kullanılamıyor (HTTP 404).")
                    continue
                }
                if http.statusCode == 429 {
                    let retryAfter = min(1.8, max(0.35, Double(http.value(forHTTPHeaderField: "Retry-After") ?? "0.45") ?? 0.45))
                    try? await Task.sleep(nanoseconds: UInt64(retryAfter * 1_000_000_000))
                    lastError = AIWordMeaningError.networkFailed("Günlük veya dakikalık Gemini API kullanım kotası doldu (HTTP 429). Kısa süre sonra tekrar deneyin.")
                    continue
                }

                if http.statusCode == 400 {
                    throw AIWordMeaningError.networkFailed("İstek biçimi veya API anahtarı geçersiz (HTTP 400).")
                }

                if http.statusCode == 401 || http.statusCode == 403 {
                    throw AIWordMeaningError.networkFailed("Gemini API anahtarı geçersiz veya erişim izni yok (HTTP \(http.statusCode)).")
                }

                if (500...599).contains(http.statusCode) {
                    lastError = AIWordMeaningError.networkFailed("Gemini sunucuları geçici olarak yoğun (HTTP \(http.statusCode)).")
                    continue
                }

                lastError = AIWordMeaningError.networkFailed("Beklenmeyen sunucu yanıtı (HTTP \(http.statusCode)).")
            } catch let err as AIWordMeaningError {
                throw err
            } catch {
                let nsErr = error as NSError
                switch nsErr.code {
                case NSURLErrorNotConnectedToInternet:
                    lastError = AIWordMeaningError.networkFailed("İnternet bağlantısı yok.")
                case NSURLErrorTimedOut:
                    lastError = AIWordMeaningError.networkFailed("İstek zaman aşımına uğradı.")
                case NSURLErrorNetworkConnectionLost:
                    lastError = AIWordMeaningError.networkFailed("Ağ bağlantısı kesildi.")
                default:
                    lastError = AIWordMeaningError.networkFailed(error.localizedDescription)
                }
            }
        }

        throw lastError
    }
}

private struct GeminiGenerateResponse: Decodable {
    let candidates: [Candidate]?

    struct Candidate: Decodable {
        let content: Content?
    }

    struct Content: Decodable {
        let parts: [Part]?
    }

    struct Part: Decodable {
        let text: String?
    }
}

struct ClassroomTurnDecision: Equatable {
    let triggered: Bool
    let reason: String
}

extension AIWordMeaningService {
    /// Sınıf konuşma transkriptini Gemini Flash ile ultra hızlı analiz edip öğretmenin öğrenciyi okumaya kaldırıp kaldırmadığını belirler.
    func evaluateClassroomTurnTrigger(
        transcript: String,
        studentKeywords: [String]
    ) async -> ClassroomTurnDecision? {
        guard let apiKey = KeychainHelper.loadGeminiAPIKey(), !apiKey.isEmpty else {
            return nil
        }
        let cleanedTranscript = String(transcript.suffix(220)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTranscript.isEmpty, !studentKeywords.isEmpty else { return nil }

        let keywordsList = studentKeywords.joined(separator: ", ")
        let prompt = """
        Sınıf içi sesli okuma asistanısın. Aşağıdaki sınıftan gelen son konuşmada öğretmen, verilen isim/tetik kelimelere sahip öğrenciyi okumaya kaldırıyor veya ona sesleniyor mu?
        Öğrenci isim/tetik kelimeleri: [\(keywordsList)]
        Sınıftan duyulan son sözler: "\(cleanedTranscript)"

        Kurallar:
        - Konuşma tanıma (STT) isimleri hafif yanlış yazmış olabilir (ör. Ahmet yerine Amhet/Ahmetçim).
        - Eğer isim yalnızca kitap/hikaye/örnek içinde geçiyorsa ve öğrenciye seslenilmiyorsa triggered=false dön.
        - Yalnızca geçerli JSON dön: {"triggered": true/false, "reason": "en fazla 5 kelimelik kısa Türkçe neden"}
        """

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": [
                "temperature": 0.0,
                "maxOutputTokens": 60
            ]
        ]
        guard let jsonBody = try? JSONSerialization.data(withJSONObject: body) else { return nil }

        var modelsToTry = Self.modelCandidates
        if let cached = cachedWorkingModel, let idx = modelsToTry.firstIndex(of: cached) {
            modelsToTry.remove(at: idx)
            modelsToTry.insert(cached, at: 0)
        }

        for model in modelsToTry.prefix(2) {
            let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
            guard let url = URL(string: endpoint) else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            request.timeoutInterval = 3.5
            request.httpBody = jsonBody

            do {
                let (data, response) = try await urlSession.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    continue
                }
                if let decoded = try? JSONDecoder().decode(GeminiGenerateResponse.self, from: data),
                   let rawText = decoded.candidates?.first?.content?.parts?.first?.text,
                   let decision = Self.parseTurnTriggerResponse(rawText) {
                    cachedWorkingModel = model
                    return decision
                }
            } catch {
                continue
            }
        }
        return nil
    }

    static func parseTurnTriggerResponse(_ raw: String) -> ClassroomTurnDecision? {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}"), start <= end {
            cleaned = String(cleaned[start...end])
        }
        guard let data = cleaned.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let triggered = obj["triggered"] as? Bool else {
            return nil
        }
        let reason = (obj["reason"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ClassroomTurnDecision(triggered: triggered, reason: reason)
    }
}
