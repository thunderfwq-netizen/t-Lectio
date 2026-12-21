import Foundation

/// Bulut ses motorları için yerel canlı kullanım süresi, tahmini maliyet, ücretsiz kota takibi
/// ve destekleyen sağlayıcılarda (ElevenLabs) canlı kredi sorgulama servisi.
struct CloudSTTUsageSnapshot: Codable, Equatable {
    var usedSeconds: Double = 0
    var spendingLimitUSD: Double = 0 // 0 = ücretsiz kota sınırı uyarısı
    var lastResetDate: Date = Date()
}

struct LiveProviderQuotaInfo: Equatable {
    let summary: String
    let remainingFraction: Double?
    let fetchedAt: Date
}

final class CloudSTTUsageStore {
    private let defaults: UserDefaults
    private let storageKey = "tlectio.cloudSTT.usage.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func snapshot(for engine: STTEngineMode) -> CloudSTTUsageSnapshot {
        let all = loadAll()
        return all[engine.rawValue] ?? CloudSTTUsageSnapshot()
    }

    func recordListeningSeconds(_ seconds: Double, for engine: STTEngineMode) {
        guard engine.isCloudProvider, seconds > 0 else { return }
        var all = loadAll()
        var entry = all[engine.rawValue] ?? CloudSTTUsageSnapshot()
        entry.usedSeconds += seconds
        all[engine.rawValue] = entry
        saveAll(all)
    }

    func setSpendingLimitUSD(_ limit: Double, for engine: STTEngineMode) {
        guard engine.isCloudProvider else { return }
        var all = loadAll()
        var entry = all[engine.rawValue] ?? CloudSTTUsageSnapshot()
        entry.spendingLimitUSD = max(0, limit)
        all[engine.rawValue] = entry
        saveAll(all)
    }

    func resetUsage(for engine: STTEngineMode) {
        guard engine.isCloudProvider else { return }
        var all = loadAll()
        var entry = all[engine.rawValue] ?? CloudSTTUsageSnapshot()
        entry.usedSeconds = 0
        entry.lastResetDate = Date()
        all[engine.rawValue] = entry
        saveAll(all)
    }

    func estimatedSpendUSD(for engine: STTEngineMode) -> Double {
        let snap = snapshot(for: engine)
        let hours = snap.usedSeconds / 3600.0
        return hours * engine.estimatedHourlyCostUSD
    }

    func usedMinutes(for engine: STTEngineMode) -> Double {
        snapshot(for: engine).usedSeconds / 60.0
    }

    func remainingFreeMinutes(for engine: STTEngineMode) -> Double {
        max(0, engine.defaultFreeLimitMinutes - usedMinutes(for: engine))
    }

    func quotaProgress(for engine: STTEngineMode) -> Double {
        let snap = snapshot(for: engine)
        if snap.spendingLimitUSD > 0 {
            return min(1.0, estimatedSpendUSD(for: engine) / snap.spendingLimitUSD)
        }
        guard engine.defaultFreeLimitMinutes > 0 else { return 0 }
        return min(1.0, (snap.usedSeconds / 60.0) / engine.defaultFreeLimitMinutes)
    }

    func isOverLimit(for engine: STTEngineMode) -> Bool {
        let snap = snapshot(for: engine)
        if snap.spendingLimitUSD > 0 {
            return estimatedSpendUSD(for: engine) >= snap.spendingLimitUSD
        }
        guard engine.defaultFreeLimitMinutes > 0 else { return false }
        return (snap.usedSeconds / 60.0) >= engine.defaultFreeLimitMinutes
    }

    /// ElevenLabs API anahtarı ile kalan canlı kredi bilgisini çeker.
    static func fetchLiveQuota(for engine: STTEngineMode, apiKey: String) async -> Result<LiveProviderQuotaInfo, Error> {
        switch engine {
        case .elevenLabsScribe:
            guard let url = URL(string: "https://api.elevenlabs.io/v1/user/subscription") else {
                return .failure(NSError(domain: "CloudSTTUsage", code: -1, userInfo: [NSLocalizedDescriptionKey: "Geçersiz ElevenLabs adresi."]))
            }
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 10
            request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    return .failure(NSError(
                        domain: "CloudSTTUsage",
                        code: http.statusCode,
                        userInfo: [NSLocalizedDescriptionKey: "ElevenLabs kota sorgusu reddedildi (HTTP \(http.statusCode)). Anahtarın geçerli olduğundan emin ol."]
                    ))
                }
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let used = json["character_count"] as? Int,
                   let limit = json["character_limit"] as? Int,
                   limit > 0 {
                    let remaining = max(0, limit - used)
                    let approxMinutes = max(0, remaining / 330)
                    let fraction = min(1.0, max(0.0, Double(remaining) / Double(limit)))
                    let summary = "Kalan: \(remaining.formatted()) / \(limit.formatted()) kredi (~\(approxMinutes) dk canlı)"
                    return .success(LiveProviderQuotaInfo(summary: summary, remainingFraction: fraction, fetchedAt: Date()))
                }
                return .failure(NSError(domain: "CloudSTTUsage", code: -2, userInfo: [NSLocalizedDescriptionKey: "ElevenLabs kredi yanıtı okunamadı."]))
            } catch {
                return .failure(error)
            }
        default:
            return .failure(NSError(
                domain: "CloudSTTUsage",
                code: -3,
                userInfo: [NSLocalizedDescriptionKey: "\(engine.shortDisplayName) canlı bakiye sorgusu için yönetim paneli gerekir; uygulama içi yerel sayaç aktif."]
            ))
        }
    }

    private func loadAll() -> [String: CloudSTTUsageSnapshot] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: CloudSTTUsageSnapshot].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func saveAll(_ dict: [String: CloudSTTUsageSnapshot]) {
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
