import Foundation
import OSLog
import SwiftUI
import UniformTypeIdentifiers

struct AppBackupPayload: Codable {
    let version: Int
    let exportedAt: Date
    let settings: AppSettings
    let progressMap: [String: SavedReadingProgress]
    let vocabulary: [VocabularyItem]
    let history: [ReadingSessionRecord]
    let learningTelemetry: LearningTelemetryData?
}

struct BackupExportDocument: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { doc in
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("tLectio_Yedek.json")
            try doc.data.write(to: tempURL, options: [.atomic])
            return SentTransferredFile(tempURL)
        }
        .suggestedFileName("tLectio_Yedek.json")
    }
}

/// Application Support altında atomik JSON dosyalarıyla güvenilir yerel saklama,
/// kalıcı okuma geçmişi ve tek dokunuşla JSON yedekleme/geri yükleme deposu.
final class PersistenceStore {
    private static let logger = Logger(subsystem: "com.tlectio.app", category: "Persistence")
    private let defaults = UserDefaults.standard
    private let ioQueue = DispatchQueue(label: "com.pdftakip.persistence.io", qos: .utility)

    private let legacySettingsKey = "pdftakip.settings.v1"
    private let legacyProgressMapKey = "pdftakip.progressMap.v1"
    private let legacyVocabularyKey = "pdftakip.vocabulary.v1"
    private let lastOpenedDocKey = "pdftakip.lastOpenedDoc.v1"

    struct LastOpenedDocument: Codable {
        let documentID: String
        let fileName: String
        let relativePath: String
    }

    private var storageDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("tLectioStorage", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func fileURL(_ name: String) -> URL {
        storageDirectory.appendingPathComponent(name)
    }

    private func writeAtomic<T: Encodable>(_ value: T, to filename: String) {
        let url = fileURL(filename)
        ioQueue.async {
            do {
                let data = try JSONEncoder().encode(value)
                try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            } catch {
                Self.logger.error("Atomik yazma hatasi (\(filename, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func writeAtomicSync<T: Encodable>(_ value: T, to filename: String) throws {
        let url = fileURL(filename)
        try ioQueue.sync {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    private func readJSON<T: Decodable>(_ type: T.Type, from filename: String) -> T? {
        let url = fileURL(filename)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            Self.logger.error("JSON okuma hatasi (\(filename, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return nil
        }
        guard !data.isEmpty else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            Self.logger.error("Bozuk JSON tespit edildi (\(filename, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            // O9: Bozuk JSON dosyası sessizce ezilmesin; .corrupt yedeği al
            let backupURL = url.appendingPathExtension("corrupt")
            try? FileManager.default.removeItem(at: backupURL)
            try? FileManager.default.copyItem(at: url, to: backupURL)
            return nil
        }
    }

    // MARK: - Ayarlar
    func loadSettings() -> AppSettings {
        if let fileVal = readJSON(AppSettings.self, from: "settings.json") {
            return fileVal
        }
        if let data = defaults.data(forKey: legacySettingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            saveSettings(decoded)
            return decoded
        }
        return AppSettings()
    }

    func saveSettings(_ settings: AppSettings) {
        writeAtomic(settings, to: "settings.json")
    }

    // MARK: - Kaldığın Yer (PDF Hash Bazlı)
    func loadProgress(for documentID: String) -> SavedReadingProgress? {
        loadAllProgress()[documentID]
    }

    func saveProgress(_ progress: SavedReadingProgress) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            var all = self.loadAllProgress()
            all[progress.documentID] = progress
            if let data = try? JSONEncoder().encode(all) {
                try? data.write(to: self.fileURL("progress.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
        }
    }

    func loadAllProgress() -> [String: SavedReadingProgress] {
        if let fileVal = readJSON([String: SavedReadingProgress].self, from: "progress.json") {
            return fileVal
        }
        if let data = defaults.data(forKey: legacyProgressMapKey),
           let decoded = try? JSONDecoder().decode([String: SavedReadingProgress].self, from: data) {
            writeAtomic(decoded, to: "progress.json")
            return decoded
        }
        return [:]
    }

    // MARK: - Kalıcı Okuma Geçmişi
    func loadHistory() -> [ReadingSessionRecord] {
        readJSON([ReadingSessionRecord].self, from: "history.json") ?? []
    }

    @discardableResult
    func appendHistory(_ record: ReadingSessionRecord) -> [ReadingSessionRecord] {
        return ioQueue.sync {
            var all = readJSON([ReadingSessionRecord].self, from: "history.json") ?? []
            all.insert(record, at: 0)
            if all.count > 120 {
                all = Array(all.prefix(120))
            }
            if let data = try? JSONEncoder().encode(all) {
                try? data.write(to: fileURL("history.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            return all
        }
    }

    /// Bekleyen tüm asenkron disk yazımlarının tamamlanmasını bekler (arka plana geçiş güvenliği).
    func flush() {
        ioQueue.sync {}
    }

    func clearHistory() {
        writeAtomic([ReadingSessionRecord](), to: "history.json")
    }

    // MARK: - Son Açılan PDF
    func saveLastOpenedDocument(documentID: String, fileName: String, localURL: URL) {
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let rel = localURL.path.replacingOccurrences(of: docsDir.path + "/", with: "")
        let record = LastOpenedDocument(documentID: documentID, fileName: fileName, relativePath: rel)
        if let data = try? JSONEncoder().encode(record) {
            defaults.set(data, forKey: lastOpenedDocKey)
        }
    }

    func loadLastOpenedDocument() -> (documentID: String, fileName: String, url: URL)? {
        guard let data = defaults.data(forKey: lastOpenedDocKey),
              let record = try? JSONDecoder().decode(LastOpenedDocument.self, from: data) else {
            return nil
        }
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fullURL = docsDir.appendingPathComponent(record.relativePath)
        guard FileManager.default.fileExists(atPath: fullURL.path) else {
            return nil
        }
        return (record.documentID, record.fileName, fullURL)
    }


    // MARK: - PDF Kütüphanesi (Kalıcı Çoklu Belge Deposu)
    func relativeDocumentsPath(for localURL: URL) -> String {
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return localURL.path.replacingOccurrences(of: docsDir.path + "/", with: "")
    }

    func loadLibrary(verifyFilesExist: Bool = true) -> [LibraryDocumentItem] {
        let stored = readJSON([LibraryDocumentItem].self, from: "library.json") ?? []
        let filtered: [LibraryDocumentItem]
        if verifyFilesExist {
            filtered = stored.filter { FileManager.default.fileExists(atPath: $0.resolvedURL.path) }
        } else {
            filtered = stored
        }
        return filtered.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
    }

    func saveLibrary(_ items: [LibraryDocumentItem]) {
        writeAtomic(items, to: "library.json")
    }

    @discardableResult
    func upsertLibraryItem(_ item: LibraryDocumentItem) -> [LibraryDocumentItem] {
        return ioQueue.sync {
            var all = readJSON([LibraryDocumentItem].self, from: "library.json") ?? []
            if let idx = all.firstIndex(where: { $0.documentID == item.documentID }) {
                let existing = all[idx]
                let merged = LibraryDocumentItem(
                    documentID: item.documentID,
                    fileName: item.fileName,
                    relativePath: item.relativePath,
                    pageCount: item.pageCount,
                    totalWordCount: item.totalWordCount,
                    addedAt: existing.addedAt,
                    lastOpenedAt: item.lastOpenedAt,
                    currentPageIndex: item.currentPageIndex,
                    currentWordIndex: item.currentWordIndex,
                    currentWordPreview: item.currentWordPreview
                )
                all[idx] = merged
            } else {
                all.insert(item, at: 0)
            }
            all.sort { $0.lastOpenedAt > $1.lastOpenedAt }
            if let data = try? JSONEncoder().encode(all) {
                try? data.write(to: fileURL("library.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            return all
        }
    }

    func updateLibraryProgress(
        documentID: String,
        pageIndex: Int,
        wordIndex: Int,
        wordPreview: String,
        totalWordCount: Int,
        pageCount: Int
    ) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            var all = self.readJSON([LibraryDocumentItem].self, from: "library.json") ?? []
            guard let idx = all.firstIndex(where: { $0.documentID == documentID }) else { return }
            all[idx].currentPageIndex = pageIndex
            all[idx].currentWordIndex = wordIndex
            all[idx].currentWordPreview = wordPreview
            all[idx].lastOpenedAt = Date()
            all.sort { $0.lastOpenedAt > $1.lastOpenedAt }
            if let data = try? JSONEncoder().encode(all) {
                try? data.write(to: self.fileURL("library.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
        }
    }

    @discardableResult
    func deleteLibraryItem(documentID: String) -> [LibraryDocumentItem] {
        return ioQueue.sync {
            var all = readJSON([LibraryDocumentItem].self, from: "library.json") ?? []
            if let idx = all.firstIndex(where: { $0.documentID == documentID }) {
                let removed = all.remove(at: idx)
                try? FileManager.default.removeItem(at: removed.resolvedURL)
                // F-04 / Y3: Tüm dil varyantlı (Caches + legacy Documents) OCR önbelleklerini temizle
                PDFExtractor.removeAllCachedOCRTokens(documentID: documentID)
            }
            if let data = try? JSONEncoder().encode(all) {
                try? data.write(to: fileURL("library.json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
            if let last = loadLastOpenedDocument(), last.documentID == documentID {
                defaults.removeObject(forKey: lastOpenedDocKey)
            }
            return all.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
        }
    }

    // MARK: - Kişisel Kelime Defteri
    func loadVocabulary() -> [VocabularyItem] {
        if let fileVal = readJSON([VocabularyItem].self, from: "vocabulary.json") {
            return fileVal
        }
        if let data = defaults.data(forKey: legacyVocabularyKey),
           let decoded = try? JSONDecoder().decode([VocabularyItem].self, from: data) {
            saveVocabulary(decoded)
            return decoded
        }
        return []
    }

    func saveVocabulary(_ items: [VocabularyItem]) {
        writeAtomic(items, to: "vocabulary.json")
    }

    // MARK: - Tam JSON Yedekleme ve Geri Yükleme
    func exportBackupData(learningTelemetry: LearningTelemetryData? = nil) -> Data {
        flush()
        let payload = AppBackupPayload(
            version: 1,
            exportedAt: Date(),
            settings: loadSettings(),
            progressMap: loadAllProgress(),
            vocabulary: loadVocabulary(),
            history: loadHistory(),
            learningTelemetry: learningTelemetry
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(payload)) ?? Data()
    }

    func importBackup(from securityScopedURL: URL) throws -> AppBackupPayload {
        let didAccess = securityScopedURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess { securityScopedURL.stopAccessingSecurityScopedResource() }
        }

        // iCloud Drive ve Dosyalar sağlayıcıları için NSFileCoordinator ile güvenli okuma
        var coordinationError: NSError?
        var readResult: Result<Data, Error>?
        let coordinator = NSFileCoordinator()
        coordinator.coordinate(readingItemAt: securityScopedURL, options: .withoutChanges, error: &coordinationError) { coordinatedURL in
            do {
                if let attrs = try? FileManager.default.attributesOfItem(atPath: coordinatedURL.path),
                   let fileSize = attrs[.size] as? NSNumber,
                   fileSize.int64Value > 25 * 1024 * 1024 {
                    throw NSError(domain: "com.tlectio.backup", code: 413, userInfo: [NSLocalizedDescriptionKey: "Yedek dosyası 25 MB sınırını aşıyor."])
                }
                let raw = try Data(contentsOf: coordinatedURL, options: .mappedIfSafe)
                readResult = .success(raw)
            } catch {
                readResult = .failure(error)
            }
        }
        if let coordinationError {
            throw coordinationError
        }
        var data: Data
        switch readResult {
        case .success(let raw):
            data = raw
        case .failure(let error):
            throw error
        case .none:
            data = try Data(contentsOf: securityScopedURL)
        }

        guard data.count <= 25 * 1024 * 1024 else {
            throw NSError(domain: "com.tlectio.backup", code: 413, userInfo: [NSLocalizedDescriptionKey: "Yedek dosyası 25 MB sınırını aşıyor."])
        }
        // Harici editörlerden gelen olası UTF-8 BOM önekini temizle
        if data.count >= 3, data[0] == 0xEF, data[1] == 0xBB, data[2] == 0xBF {
            data = data.dropFirst(3)
        }
        let payload: AppBackupPayload
        do {
            payload = try JSONDecoder().decode(AppBackupPayload.self, from: data)
        } catch {
            throw NSError(
                domain: "com.tlectio.backup",
                code: 422,
                userInfo: [NSLocalizedDescriptionKey: "Seçilen dosya geçerli bir t'Lectio JSON yedeği değil."]
            )
        }

        guard payload.version == 1 else {
            throw NSError(domain: "com.tlectio.backup", code: 422, userInfo: [NSLocalizedDescriptionKey: "Desteklenmeyen yedek sürümü: \(payload.version)."])
        }

        // Tüm JSON verilerini diske dokunmadan önce bellekte serileştir
        let encoder = JSONEncoder()
        var staged: [(String, Data)] = [
            ("settings.json", try encoder.encode(payload.settings)),
            ("progress.json", try encoder.encode(payload.progressMap)),
            ("vocabulary.json", try encoder.encode(payload.vocabulary)),
            ("history.json", try encoder.encode(payload.history))
        ]

        if let telemetry = payload.learningTelemetry {
            staged.append(("learning_intelligence.json", try encoder.encode(telemetry)))
        }

        // Atomik işlem: Mevcut dosyaları yedekle, hepsini yaz, hata olursa tam geri al (rollback)
        try ioQueue.sync {
            let fm = FileManager.default
            var backups: [(target: URL, original: Data?)] = []
            for (name, _) in staged {
                let target = fileURL(name)
                let original = fm.fileExists(atPath: target.path) ? try Data(contentsOf: target) : nil
                backups.append((target, original))
            }
            do {
                for (name, encoded) in staged {
                    try encoded.write(to: fileURL(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                }
            } catch {
                for snap in backups {
                    if let orig = snap.original {
                        try? orig.write(to: snap.target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                    } else {
                        try? fm.removeItem(at: snap.target)
                    }
                }
                throw error
            }
        }
        return payload
    }
}
