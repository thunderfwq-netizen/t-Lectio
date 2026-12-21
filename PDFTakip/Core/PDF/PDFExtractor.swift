import Foundation
import OSLog
import PDFKit
import CryptoKit

enum PDFExtractionError: LocalizedError {
    case unreadableDocument
    case encryptedPDF
    case insufficientStorage
    case noTextLayer
    case ocrFailed
    case copyFailed
    case cancelled

    var errorDescription: String? {
        switch self {
        case .unreadableDocument:
            return "PDF dosyası açılamadı veya bozuk."
        case .encryptedPDF:
            return "Bu PDF şifreli veya kilitli. Lütfen şifresiz bir kopya seçin."
        case .insufficientStorage:
            return "Cihazda bu PDF'i içe aktarmak için yeterli boş depolama alanı yok."
        case .noTextLayer:
            return "Bu PDF'de okunabilir metin bulunamadı."
        case .ocrFailed:
            return "Taranmış PDF sayfalarından metin çıkarılamadı. Görüntü netliğini kontrol edin."
        case .copyFailed:
            return "PDF dosyası uygulama klasörüne kopyalanamadı. Disk alanını kontrol edin."
        case .cancelled:
            return "PDF açma işlemi iptal edildi."
        }
    }
}

final class PDFExtractor: Sendable {
    private static let logger = Logger(subsystem: "com.tlectio.app", category: "PDFExtractor")
    private static let maxSingleOCRCacheBytes: Int = 24 * 1024 * 1024
    static let largePDFCachePageThreshold: Int = 40
    static let largePDFCacheTokenThreshold: Int = 5_000

    static func shouldCacheExtractedDocument(usedOCR: Bool, pageCount: Int, tokenCount: Int) -> Bool {
        usedOCR || pageCount >= largePDFCachePageThreshold || tokenCount >= largePDFCacheTokenThreshold
    }
    private static let importedFolderName = "ImportedPDFs"
    private static let ocrCacheFolderName = "OCRCache"
    private static let cachedWordRegex = try? NSRegularExpression(pattern: #"[^\s\u2014\u2013/()\[\]{}«»"“”…;:•·|]+"#, options: [])
    private let ocrService = VisionOCRService()

    func importAndExtract(
        from securityScopedURL: URL,
        localeIdentifier: String,
        shouldCancel: (() -> Bool)? = nil,
        onStatusUpdate: ((String) -> Void)? = nil
    ) throws -> ExtractedPDFDocument {
        let didStartAccessing = securityScopedURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                securityScopedURL.stopAccessingSecurityScopedResource()
            }
        }

        let (localURL, docHash, didCreateNewFile) = try streamCopyAndHash(
            from: securityScopedURL,
            originalName: securityScopedURL.lastPathComponent,
            shouldCancel: shouldCancel
        )

        do {
            return try extractFromLocalURL(
                localURL,
                documentID: docHash,
                fileName: securityScopedURL.lastPathComponent,
                localeIdentifier: localeIdentifier,
                shouldCancel: shouldCancel,
                onStatusUpdate: onStatusUpdate
            )
        } catch {
            // F-05: Çıkarım başarısız veya iptal edilirse yalnızca bu işlemde oluşturulan sahipsiz kopyayı temizle
            if didCreateNewFile {
                try? FileManager.default.removeItem(at: localURL)
            }
            throw error
        }
    }

    /// Dosyanın ilk 1024 baytında standart "%PDF-" başlığını O(1) sürede doğrular (sıfır RAM yükü).
    private static func hasValidPDFHeader(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 1024), !head.isEmpty else { return false }
        return head.range(of: Data("%PDF-".utf8)) != nil
    }

    func extractFromLocalURL(
        _ url: URL,
        documentID: String,
        fileName: String,
        localeIdentifier: String,
        shouldCancel: (() -> Bool)? = nil,
        onStatusUpdate: ((String) -> Void)? = nil
    ) throws -> ExtractedPDFDocument {
        // Sıfır-yük 5 baytlık PDF sihirli başlık doğrulaması (bozuk/yeniden adlandırılmış dosyaları PDFKit'ten önce keser)
        guard Self.hasValidPDFHeader(at: url) else {
            throw PDFExtractionError.unreadableDocument
        }
        guard let pdfDoc = PDFDocument(url: url) else {
            throw PDFExtractionError.unreadableDocument
        }
        // O6: Şifreli/kilitli PDF'leri OCR'ye gönderip CPU harcamadan erken bildir
        if pdfDoc.isLocked {
            throw PDFExtractionError.encryptedPDF
        }

        // F-03: Versiyonlu OCR önbelleği varsa tokenlar + failedOCRPages ile birlikte anında yükle (<0.1 sn)
        if let cached = loadCachedOCRDocument(documentID: documentID, localeIdentifier: localeIdentifier), !cached.tokens.isEmpty {
            return ExtractedPDFDocument(
                documentID: documentID,
                fileName: fileName,
                localURL: url,
                pageCount: pdfDoc.pageCount,
                tokens: cached.tokens,
                failedOCRPages: cached.failedOCRPages
            )
        }

        var allTokens: [WordToken] = []
        var allSentences: [String] = []
        var failedOCRPages: [Int] = []
        var globalIndex = 0
        var usedOCR = false
        var wasCancelled = false
        let wordRegex = Self.cachedWordRegex

        for pageIndex in 0..<pdfDoc.pageCount {
            if shouldCancel?() == true {
                wasCancelled = true
                break
            }
            autoreleasepool {
                guard let page = pdfDoc.page(at: pageIndex) else { return }
                let rawPageText = page.string ?? ""
                let letterCount = rawPageText.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count

                // Sayfada metin katmanı yoksa cihaz içi Apple Vision OCR ile oku
                if letterCount < 3 {
                    usedOCR = true
                    onStatusUpdate?("Taranmış PDF OCR ile okunuyor: Sayfa \(pageIndex + 1) / \(pdfDoc.pageCount)")
                    // Cihaz ciddi ısınma durumundaysa termal nefes alma molası ver (iOS termal kesmesini önler)
                    let thermal = ProcessInfo.processInfo.thermalState
                    if thermal == .serious || thermal == .critical {
                        Thread.sleep(forTimeInterval: 0.15)
                    }
                    let ocrResult = ocrService.extractTokens(
                        from: page,
                        pageIndex: pageIndex,
                        startingIndex: globalIndex,
                        startingSentenceIndex: allSentences.count,
                        localeIdentifier: localeIdentifier
                    )
                    if ocrResult.tokens.isEmpty {
                        failedOCRPages.append(pageIndex)
                    } else {
                        allTokens.append(contentsOf: ocrResult.tokens)
                        allSentences.append(contentsOf: ocrResult.sentences)
                        globalIndex += ocrResult.tokens.count
                    }
                    return
                }

                let nsText = rawPageText as NSString
                let fullRange = NSRange(location: 0, length: nsText.length)
                guard let matches = wordRegex?.matches(in: rawPageText, options: [], range: fullRange) else {
                    return
                }

                var matchIdx = 0
                var currentSentenceEnd = -1
                while matchIdx < matches.count {
                    let match = matches[matchIdx]
                    var wordRaw = nsText.substring(with: match.range)
                    var combinedRange = match.range

                    let endsWithHyphen = wordRaw.hasSuffix("-") || wordRaw.hasSuffix("\u{00AD}") || wordRaw.hasSuffix("\u{2010}")
                    if endsWithHyphen,
                       wordRaw.count > 1,
                       matchIdx + 1 < matches.count {
                        let nextMatch = matches[matchIdx + 1]
                        let betweenRange = NSRange(
                            location: match.range.location + match.range.length,
                            length: max(0, nextMatch.range.location - (match.range.location + match.range.length))
                        )
                        let betweenText = nsText.substring(with: betweenRange)
                        if betweenText.contains("\n") || betweenText.contains("\r") {
                            let nextWord = nsText.substring(with: nextMatch.range)
                            wordRaw = String(wordRaw.dropLast()) + nextWord
                            combinedRange = NSUnionRange(match.range, nextMatch.range)
                            matchIdx += 1
                        }
                    }

                    let normalized = TextNormalizer.normalizeWord(wordRaw, localeIdentifier: localeIdentifier)
                    if !normalized.isEmpty {
                        let selection = page.selection(for: combinedRange)
                        var rect = selection?.bounds(for: page) ?? .zero
                        if rect.isEmpty, let lineSel = selection?.selectionsByLine().first {
                            rect = lineSel.bounds(for: page)
                        }
                        let sentenceIdx: Int
                        if let lastIdx = allSentences.indices.last,
                           currentSentenceEnd > combinedRange.location {
                            sentenceIdx = lastIdx
                        } else {
                            let (sentence, endLoc) = extractSentenceWithEnd(nsText: nsText, around: combinedRange)
                            sentenceIdx = allSentences.count
                            allSentences.append(String(sentence.prefix(180)))
                            currentSentenceEnd = endLoc
                        }

                        let token = WordToken(
                            id: globalIndex,
                            index: globalIndex,
                            pageIndex: pageIndex,
                            rawText: wordRaw,
                            normalizedText: normalized,
                            bounds: rect,
                            sentenceIndex: sentenceIdx
                        )
                        allTokens.append(token)
                        globalIndex += 1
                    }

                    matchIdx += 1
                }
            }
        }

        if wasCancelled { throw PDFExtractionError.cancelled }
        guard !allTokens.isEmpty else {
            throw usedOCR ? PDFExtractionError.ocrFailed : PDFExtractionError.noTextLayer
        }

        // (4).zip uyumu: PDFKit ham okuma sırası korunur
        let orderedTokens = allTokens
        if Self.shouldCacheExtractedDocument(
            usedOCR: usedOCR,
            pageCount: pdfDoc.pageCount,
            tokenCount: orderedTokens.count
        ) {
            saveCachedOCRTokens(
                orderedTokens,
                failedOCRPages: failedOCRPages,
                documentID: documentID,
                localeIdentifier: localeIdentifier
            )
        }

        return ExtractedPDFDocument(
            documentID: documentID,
            fileName: fileName,
            localURL: url,
            pageCount: pdfDoc.pageCount,
            tokens: orderedTokens,
            sentences: allSentences,
            failedOCRPages: failedOCRPages
        )
    }

    private func extractSentenceWithEnd(nsText: NSString, around range: NSRange) -> (String, Int) {
        let len = nsText.length
        var start = range.location
        let terminators: [unichar] = [0x002E, 0x0021, 0x003F, 0x000A, 0x000D] // . ! ? \n \r
        while start > 0 && (range.location - start) < 120 {
            let ch = nsText.character(at: start - 1)
            if terminators.contains(ch) { break }
            start -= 1
        }
        var end = range.location + range.length
        while end < len && (end - start) < 180 {
            let ch = nsText.character(at: end)
            end += 1
            if terminators.contains(ch) { break }
        }
        let raw = nsText.substring(with: NSRange(location: start, length: max(0, end - start)))
        let cleaned = raw
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (cleaned, end)
    }


    /// Büyük PDF dosyalarını (100+ MB) tümünü belleğe almadan 1 MB'lık parçalarla diske kopyalar ve aynı anda SHA-256 özetini hesaplar.
    private func streamCopyAndHash(
        from sourceURL: URL,
        originalName: String,
        shouldCancel: (() -> Bool)? = nil
    ) throws -> (localURL: URL, hash: String, didCreateNewFile: Bool) {
        let fm = FileManager.default
        let docsDir = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folderURL = docsDir.appendingPathComponent(Self.importedFolderName, isDirectory: true)
        try fm.createDirectory(at: folderURL, withIntermediateDirectories: true)

        // Disk doluluğu ön kontrolü: dosya boyutu x 1.5 + 32 MB güvenli pay
        if let srcVals = try? sourceURL.resourceValues(forKeys: [.fileSizeKey]),
           let fileSize = srcVals.fileSize, fileSize > 0,
           let volVals = try? docsDir.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let freeBytes = volVals.volumeAvailableCapacityForImportantUsage {
            let requiredBytes = Int64(Double(fileSize) * 1.5) + (32 * 1_048_576)
            if freeBytes < requiredBytes {
                throw PDFExtractionError.insufficientStorage
            }
        }

        let tempURL = folderURL.appendingPathComponent(".tmp_\(UUID().uuidString).pdf")
        defer {
            if fm.fileExists(atPath: tempURL.path) {
                try? fm.removeItem(at: tempURL)
            }
        }

        guard fm.createFile(atPath: tempURL.path, contents: nil) else {
            throw PDFExtractionError.copyFailed
        }

        let reader: FileHandle
        let writer: FileHandle
        do {
            reader = try FileHandle(forReadingFrom: sourceURL)
            writer = try FileHandle(forWritingTo: tempURL)
        } catch {
            throw PDFExtractionError.copyFailed
        }

        defer {
            try? reader.close()
            try? writer.close()
        }

        var hasher = SHA256()
        let chunkSize = 1_048_576 // 1 MB sabit bellek tamponu
        var wasCancelled = false

        do {
            while true {
                if shouldCancel?() == true {
                    wasCancelled = true
                    break
                }
                let chunk: Data? = try autoreleasepool {
                    let slice = try reader.read(upToCount: chunkSize)
                    if let slice, !slice.isEmpty {
                        hasher.update(data: slice)
                        try writer.write(contentsOf: slice)
                        return slice
                    }
                    return nil
                }
                if chunk == nil {
                    break
                }
            }
        } catch {
            throw PDFExtractionError.copyFailed
        }

        if wasCancelled {
            throw PDFExtractionError.cancelled
        }

        let digest = hasher.finalize()
        let hash = digest.map { String(format: "%02x", $0) }.joined()
        let safeFileName = "\(hash.prefix(16))_\(originalName)"
        let destination = folderURL.appendingPathComponent(safeFileName)

        let existedBefore = fm.fileExists(atPath: destination.path)
        do {
            if existedBefore {
                _ = try fm.replaceItemAt(destination, withItemAt: tempURL)
            } else {
                try fm.moveItem(at: tempURL, to: destination)
            }
        } catch {
            throw PDFExtractionError.copyFailed
        }

        return (destination, hash, !existedBefore)
    }

    static func ocrCacheFileName(documentID: String, localeIdentifier: String) -> String {
        let safeLocale = localeIdentifier
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = safeLocale.isEmpty ? "default" : safeLocale
        return "\(documentID.prefix(24))_\(suffix).json"
    }

    private static func ocrCacheDirectoryURL() -> URL {
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        var folderURL = cachesDir.appendingPathComponent(Self.ocrCacheFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        var rv = URLResourceValues()
        rv.isExcludedFromBackup = true
        try? folderURL.setResourceValues(rv)
        return folderURL
    }

    private static func legacyOCRCacheDirectoryURL() -> URL {
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docsDir.appendingPathComponent(Self.ocrCacheFolderName, isDirectory: true)
    }

    private func ocrCacheURL(documentID: String, localeIdentifier: String) -> URL {
        Self.ocrCacheDirectoryURL()
            .appendingPathComponent(Self.ocrCacheFileName(documentID: documentID, localeIdentifier: localeIdentifier))
    }

    func saveCachedOCRTokens(
        _ tokens: [WordToken],
        failedOCRPages: [Int] = [],
        documentID: String,
        localeIdentifier: String
    ) {
        guard !tokens.isEmpty else { return }
        let url = ocrCacheURL(documentID: documentID, localeIdentifier: localeIdentifier)
        let compact = tokens.map {
            CompactCachedToken(
                id: $0.id,
                index: $0.index,
                pageIndex: $0.pageIndex,
                rawText: $0.rawText,
                normalizedText: $0.normalizedText,
                bounds: $0.bounds
            )
        }
        let payload = CachedOCRDocument(
            schemaVersion: CachedOCRDocument.currentSchemaVersion,
            localeIdentifier: localeIdentifier,
            failedOCRPages: failedOCRPages,
            tokens: compact
        )
        if let data = try? JSONEncoder().encode(payload), data.count <= Self.maxSingleOCRCacheBytes {
            try? data.write(to: url, options: .atomic)
            pruneOCRCacheIfNeeded(excluding: url)
        }
    }

    static func removeAllCachedOCRTokens(documentID: String) {
        let docPrefix = String(documentID.prefix(24))
        let scopedPrefix = "\(docPrefix)_"
        let legacyName = "\(docPrefix).json"
        for folderURL in [ocrCacheDirectoryURL(), legacyOCRCacheDirectoryURL()] {
            guard let files = try? FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) else {
                continue
            }
            for fileURL in files {
                let name = fileURL.lastPathComponent
                if name == legacyName || name.hasPrefix(scopedPrefix) {
                    try? FileManager.default.removeItem(at: fileURL)
                }
            }
        }
    }

    func removeCachedOCRTokens(documentID: String) {
        Self.removeAllCachedOCRTokens(documentID: documentID)
    }

    /// O4: Yeni yazılan dosyayı budama dışı bırakır; 40 MB sınırında en eski dosyaları temizler.
    private func pruneOCRCacheIfNeeded(maxTotalBytes: Int = 64 * 1024 * 1024, excluding protectedURL: URL? = nil) {
        let fm = FileManager.default
        let folderURL = Self.ocrCacheDirectoryURL()
        guard let urls = try? fm.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else { return }

        var entries: [(url: URL, size: Int, modified: Date)] = []
        var totalBytes = 0
        for u in urls {
            let values = try? u.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = values?.fileSize ?? 0
            let mod = values?.contentModificationDate ?? .distantPast
            entries.append((u, size, mod))
            totalBytes += size
        }

        guard totalBytes > maxTotalBytes else { return }
        entries.sort { $0.modified < $1.modified }
        for entry in entries {
            if totalBytes <= maxTotalBytes { break }
            if let protectedURL, entry.url.standardizedFileURL == protectedURL.standardizedFileURL {
                continue
            }
            try? fm.removeItem(at: entry.url)
            totalBytes -= entry.size
        }
    }

    private func loadCachedOCRDocument(
        documentID: String,
        localeIdentifier: String
    ) -> (tokens: [WordToken], failedOCRPages: [Int])? {
        let scopedName = Self.ocrCacheFileName(documentID: documentID, localeIdentifier: localeIdentifier)
        let legacyName = "\(documentID.prefix(24)).json"
        let candidates = [
            Self.ocrCacheDirectoryURL().appendingPathComponent(scopedName),
            Self.legacyOCRCacheDirectoryURL().appendingPathComponent(scopedName),
            Self.legacyOCRCacheDirectoryURL().appendingPathComponent(legacyName)
        ]

        for candidate in candidates {
            if let values = try? candidate.resourceValues(forKeys: [.fileSizeKey]),
               let fileSize = values.fileSize,
               fileSize > Self.maxSingleOCRCacheBytes {
                Self.logger.warning("OCR onbellek dosyasi boyut sinirini asti (\(fileSize) bayt); atlanip temizleniyor.")
                try? FileManager.default.removeItem(at: candidate)
                continue
            }
            let decoded: (tokens: [WordToken], failedPages: [Int], needsLegacyMigration: Bool)? = autoreleasepool {
                guard let data = try? Data(contentsOf: candidate, options: .mappedIfSafe) else { return nil }
                if let v2 = try? JSONDecoder().decode(CachedOCRDocument.self, from: data), !v2.tokens.isEmpty {
                    return (Self.rebuildSentenceContexts(from: v2.tokens), v2.failedOCRPages, false)
                }
                if let legacy = try? JSONDecoder().decode([WordToken].self, from: data), !legacy.isEmpty {
                    return (legacy, [], true)
                }
                return nil
            }
            if let decoded {
                if decoded.needsLegacyMigration {
                    // Bellek haritası bırakıldıktan sonra eski formatı yeni Caches dizinine v2 olarak taşı
                    saveCachedOCRTokens(decoded.tokens, failedOCRPages: [], documentID: documentID, localeIdentifier: localeIdentifier)
                }
                return (decoded.tokens, decoded.failedPages)
            }
        }
        return nil
    }

    /// S9: Kompakt önbellekten yüklenen tokenlarda sıfır cümle kopyasıyla anında WordToken üretir.
    private static func rebuildSentenceContexts(from compact: [CompactCachedToken]) -> [WordToken] {
        compact.map { item in
            WordToken(
                id: item.id,
                index: item.index,
                pageIndex: item.pageIndex,
                rawText: item.rawText,
                normalizedText: item.normalizedText,
                bounds: item.bounds,
                sentenceIndex: -1
            )
        }
    }

    /// Test 11: Sayfa genişliğine göre iki belirgin sütun tespit edilirse sol sütunu üstten alta, ardından sağ sütunu sıralar.
    static func reorderTwoColumnPagesIfNeeded(_ tokens: [WordToken], pdfDoc: PDFDocument) -> [WordToken] {
        guard !tokens.isEmpty else { return tokens }
        let grouped = Dictionary(grouping: tokens, by: \.pageIndex)
        var reordered: [WordToken] = []
        reordered.reserveCapacity(tokens.count)
        var nextIndex = 0

        for pageIndex in grouped.keys.sorted() {
            guard let pageTokens = grouped[pageIndex], !pageTokens.isEmpty else { continue }
            let pageWidth = pdfDoc.page(at: pageIndex)?.bounds(for: .mediaBox).width ?? 0
            let sortedPage: [WordToken]
            if pageWidth > 200, pageTokens.count >= 24 {
                let midX = pageWidth * 0.5
                let gutterHalf = pageWidth * 0.04
                let valid = pageTokens.filter { $0.bounds != .zero }
                let leftCount = valid.filter { $0.bounds.maxX <= midX + gutterHalf }.count
                let rightCount = valid.filter { $0.bounds.minX >= midX - gutterHalf }.count
                let crossing = valid.filter { $0.bounds.minX < midX - gutterHalf && $0.bounds.maxX > midX + gutterHalf }.count
                let isTwoColumn = leftCount >= 10 && rightCount >= 10 && Double(crossing) / Double(max(1, valid.count)) < 0.12

                if isTwoColumn {
                    let leftCol = pageTokens.filter { $0.bounds.midX < midX }.sorted { a, b in
                        if abs(a.bounds.midY - b.bounds.midY) > 6.0 { return a.bounds.midY > b.bounds.midY }
                        return a.bounds.minX < b.bounds.minX
                    }
                    let rightCol = pageTokens.filter { $0.bounds.midX >= midX }.sorted { a, b in
                        if abs(a.bounds.midY - b.bounds.midY) > 6.0 { return a.bounds.midY > b.bounds.midY }
                        return a.bounds.minX < b.bounds.minX
                    }
                    sortedPage = leftCol + rightCol
                } else {
                    sortedPage = pageTokens
                }
            } else {
                sortedPage = pageTokens
            }

            for tok in sortedPage {
                reordered.append(
                    WordToken(
                        id: nextIndex,
                        index: nextIndex,
                        pageIndex: tok.pageIndex,
                        rawText: tok.rawText,
                        normalizedText: tok.normalizedText,
                        bounds: tok.bounds,
                        sentenceIndex: tok.sentenceIndex
                    )
                )
                nextIndex += 1
            }
        }
        return reordered
    }
}
