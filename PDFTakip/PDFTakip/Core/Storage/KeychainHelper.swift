import Foundation
import Security

enum KeychainHelper {
    private static let service = "com.tlectio.app.secrets"
    private static let deepgramAccount = "deepgram_api_key"
    private static let geminiAccount = "gemini_api_key"
    private static let groqAccount = "groq_api_key"
    private static let cloudflareTokenAccount = "cloudflare_api_token"
    private static let cloudflareAccountIDAccount = "cloudflare_account_id"
    private static let azureRegionDefaultsKey = "tlectio.azureSpeech.region"

    /// Önce mevcut kaydı SecItemUpdate ile günceller; yoksa SecItemAdd ile ekler.
    /// Böylece yazım hatasında eski geçerli anahtar asla silinmez.
    /// Güvenlik notu: Arka plan ses / PiP WebSocket yeniden bağlantılarının kilitli ekranda
    /// kesilmemesi için kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly bilinçli seçilmiştir;
    /// anahtarlar iCloud/yedeklere aktarılmaz (ThisDeviceOnly).
    private static func upsertSecret(_ data: Data, account: String) -> Bool {
        let lookupQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecAttrAccount as String: account
        ]
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(lookupQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        if updateStatus == errSecItemNotFound {
            var addQuery = lookupQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }
        return false
    }

    @discardableResult
    private static func saveSecret(_ key: String, account: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return deleteSecret(account: account)
        }
        return upsertSecret(data, account: account)
    }

    private static func loadSecret(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else {
            return nil
        }
        return key
    }

    @discardableResult
    private static func deleteSecret(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    // MARK: - Motor Bazlı Genel API Anahtarı Saklama
    @discardableResult
    static func saveAPIKey(_ key: String, for engine: STTEngineMode) -> Bool {
        guard let account = engine.keyAccountName else { return false }
        return saveSecret(key, account: account)
    }

    static func loadAPIKey(for engine: STTEngineMode) -> String? {
        guard let account = engine.keyAccountName else { return nil }
        return loadSecret(account: account)
    }

    @discardableResult
    static func deleteAPIKey(for engine: STTEngineMode) -> Bool {
        guard let account = engine.keyAccountName else { return true }
        return deleteSecret(account: account)
    }

    // MARK: - Azure AI Speech Bölgesi (Örn: westeurope, eastus)
    static func saveAzureRegion(_ region: String) {
        let cleaned = region
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let finalValue = cleaned.isEmpty ? "westeurope" : cleaned
        UserDefaults.standard.set(finalValue, forKey: azureRegionDefaultsKey)
    }

    static func loadAzureRegion() -> String {
        let saved = UserDefaults.standard.string(forKey: azureRegionDefaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return saved.isEmpty ? "westeurope" : saved
    }

    // MARK: - Deepgram API Anahtarı (Geriye Dönük Uyumluluk)
    @discardableResult
    static func saveDeepgramAPIKey(_ key: String) -> Bool {
        saveSecret(key, account: deepgramAccount)
    }

    static func loadDeepgramAPIKey() -> String? {
        loadSecret(account: deepgramAccount)
    }

    @discardableResult
    static func deleteDeepgramAPIKey() -> Bool {
        deleteSecret(account: deepgramAccount)
    }

    // MARK: - Gemini Yapay Zeka API Anahtarı
    @discardableResult
    static func saveGeminiAPIKey(_ key: String) -> Bool {
        saveSecret(key, account: geminiAccount)
    }

    static func loadGeminiAPIKey() -> String? {
        loadSecret(account: geminiAccount)
    }

    @discardableResult
    static func deleteGeminiAPIKey() -> Bool {
        deleteSecret(account: geminiAccount)
    }

    // MARK: - Groq Sıra Uyarısı API Anahtarı
    @discardableResult
    static func saveGroqAPIKey(_ key: String) -> Bool {
        saveSecret(key, account: groqAccount)
    }

    static func loadGroqAPIKey() -> String? {
        loadSecret(account: groqAccount)
    }

    @discardableResult
    static func deleteGroqAPIKey() -> Bool {
        deleteSecret(account: groqAccount)
    }

    // MARK: - Cloudflare Workers AI Sıra Uyarısı Kimlik Bilgileri
    @discardableResult
    static func saveCloudflareAPIToken(_ token: String) -> Bool {
        saveSecret(token, account: cloudflareTokenAccount)
    }

    static func loadCloudflareAPIToken() -> String? {
        loadSecret(account: cloudflareTokenAccount)
    }

    @discardableResult
    static func deleteCloudflareAPIToken() -> Bool {
        deleteSecret(account: cloudflareTokenAccount)
    }

    @discardableResult
    static func saveCloudflareAccountID(_ accountID: String) -> Bool {
        saveSecret(accountID, account: cloudflareAccountIDAccount)
    }

    static func loadCloudflareAccountID() -> String? {
        loadSecret(account: cloudflareAccountIDAccount)
    }

    @discardableResult
    static func deleteCloudflareAccountID() -> Bool {
        deleteSecret(account: cloudflareAccountIDAccount)
    }
}
