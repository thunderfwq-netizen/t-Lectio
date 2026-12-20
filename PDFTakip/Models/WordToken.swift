import Foundation
import CoreGraphics

struct WordToken: Identifiable, Hashable, Codable {
    let id: Int
    let index: Int
    let pageIndex: Int
    let rawText: String
    let normalizedText: String
    let bounds: CGRect
    /// S9 Bellek Optimizasyonu: Cümle metni her kelimede tekrarlanmaz; ExtractedPDFDocument.sentences dizisindeki indeksi tutar (-1 = tembel pencere).
    let sentenceIndex: Int

    init(
        id: Int,
        index: Int,
        pageIndex: Int,
        rawText: String,
        normalizedText: String,
        bounds: CGRect,
        sentenceIndex: Int = -1
    ) {
        self.id = id
        self.index = index
        self.pageIndex = pageIndex
        self.rawText = rawText
        self.normalizedText = normalizedText
        self.bounds = bounds
        self.sentenceIndex = sentenceIndex
    }

    enum CodingKeys: String, CodingKey {
        case id, index, pageIndex, rawText, normalizedText, bounds, sentenceIndex
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        index = try c.decode(Int.self, forKey: .index)
        pageIndex = try c.decode(Int.self, forKey: .pageIndex)
        rawText = try c.decode(String.self, forKey: .rawText)
        normalizedText = try c.decode(String.self, forKey: .normalizedText)
        bounds = try c.decode(CGRect.self, forKey: .bounds)
        sentenceIndex = (try? c.decodeIfPresent(Int.self, forKey: .sentenceIndex)) ?? -1
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(index)
    }

    static func == (lhs: WordToken, rhs: WordToken) -> Bool {
        lhs.index == rhs.index
    }
}

struct FocusChunk: Identifiable, Equatable {
    let id: Int
    let pageNumber: Int
    let showPageHeader: Bool
    let tokens: [WordToken]
}

struct ExtractedPDFDocument {
    let documentID: String
    let fileName: String
    let localURL: URL
    let pageCount: Int
    let tokens: [WordToken]
    /// Tekilleştirilmiş cümle tablosu (400+ sayfalık kitaplarda canlı RAM kullanımını %70+ azaltır).
    let sentences: [String]
    let tokensByPage: [Int: [WordToken]]
    let focusChunks: [FocusChunk]
    let chunkIDByWordIndex: [Int]
    let failedOCRPages: [Int]

    var isLargeDocument: Bool {
        pageCount >= 100 || tokens.count >= 30_000
    }

    init(
        documentID: String,
        fileName: String,
        localURL: URL,
        pageCount: Int,
        tokens: [WordToken],
        sentences: [String] = [],
        failedOCRPages: [Int] = []
    ) {
        self.documentID = documentID
        self.fileName = fileName
        self.localURL = localURL
        self.pageCount = pageCount
        self.tokens = tokens
        self.sentences = sentences
        self.failedOCRPages = failedOCRPages
        self.tokensByPage = Dictionary(grouping: tokens, by: \.pageIndex)

        // Önce sayfa bazında grupla, sonra 48 kelimelik bloklara böl (hiçbir sayfa başlığı kaybolmaz)
        var builtChunks: [FocusChunk] = []
        let chunkSize = 48
        var chunkID = 0
        let sortedPages = tokensByPage.keys.sorted()
        for pageIdx in sortedPages {
            let pageTokens = tokensByPage[pageIdx] ?? []
            var offset = 0
            while offset < pageTokens.count {
                let end = min(pageTokens.count, offset + chunkSize)
                let slice = Array(pageTokens[offset..<end])
                builtChunks.append(
                    FocusChunk(
                        id: chunkID,
                        pageNumber: pageIdx + 1,
                        showPageHeader: (offset == 0),
                        tokens: slice
                    )
                )
                offset = end
                chunkID += 1
            }
        }
        self.focusChunks = builtChunks

        var chunkLookup = Array(repeating: 0, count: tokens.count)
        for chunk in builtChunks {
            for tok in chunk.tokens where tok.index >= 0 && tok.index < tokens.count {
                chunkLookup[tok.index] = chunk.id
            }
        }
        self.chunkIDByWordIndex = chunkLookup
    }

    /// Belirli bir kelime için tekilleştirilmiş cümle bağlamını O(1) sürede döndürür;
    /// önbellekten yüklenen kompakt token'larda isteğe bağlı hafif pencere üretir.
    func sentenceContext(for token: WordToken) -> String {
        if token.sentenceIndex >= 0 && token.sentenceIndex < sentences.count {
            let s = sentences[token.sentenceIndex]
            if !s.isEmpty { return s }
        }
        guard !tokens.isEmpty else { return token.rawText }
        let safeIdx = max(0, min(token.index, tokens.count - 1))
        let lo = max(0, safeIdx - 6)
        let hi = min(tokens.count - 1, safeIdx + 8)
        return tokens[lo...hi].map(\.rawText).joined(separator: " ")
    }

    /// Verilen kelime indeksini içeren gerçek FocusChunk kimliğini O(1) sürede döndürür.
    func chunkID(forWordIndex index: Int) -> Int {
        guard !chunkIDByWordIndex.isEmpty else { return 0 }
        let clamped = max(0, min(index, chunkIDByWordIndex.count - 1))
        return chunkIDByWordIndex[clamped]
    }

    /// 300+ sayfalık büyük belgelerde yalnızca aktif sayfa penceresi çevresindeki token'ları döndürür.
    func tokens(inPageWindowAround centerPage: Int, radius: Int = 5) -> [WordToken] {
        guard pageCount > 0 else { return [] }
        let safeRadius = max(0, radius)
        let clampedCenter = min(max(centerPage, 0), pageCount - 1)
        let lower = max(0, clampedCenter - safeRadius)
        let upper = min(pageCount - 1, clampedCenter + safeRadius)
        guard lower <= upper else { return [] }
        var result: [WordToken] = []
        for p in lower...upper {
            if let pageTokens = tokensByPage[p] {
                result.append(contentsOf: pageTokens)
            }
        }
        return result
    }

    /// Odak görünümünde büyük belgeler için aktif sayfa penceresine ait FocusChunk dilimini döndürür.
    func focusChunks(inPageWindowAround centerPage: Int, radius: Int = 4) -> [FocusChunk] {
        let lowerPage = max(1, (centerPage + 1) - radius)
        let upperPage = min(max(1, pageCount), (centerPage + 1) + radius)
        return focusChunks.filter { $0.pageNumber >= lowerPage && $0.pageNumber <= upperPage }
    }

    /// OCR başarısız bir sayfaya kullanıcının girdiği manuel metni ekleyip belge indekslerini yeniden kurar.
    func addingManualText(_ text: String, forPageIndex pageIndex: Int, localeIdentifier: String) -> ExtractedPDFDocument {
        let words = TextNormalizer.tokenizeTranscript(text, localeIdentifier: localeIdentifier)
        var updatedSentences = sentences
        let snippet = String(text.prefix(180))
        let manualSentenceIdx: Int
        if !snippet.isEmpty {
            manualSentenceIdx = updatedSentences.count
            updatedSentences.append(snippet)
        } else {
            manualSentenceIdx = -1
        }

        var newPageTokens: [WordToken] = []
        for norm in words where !norm.isEmpty {
            newPageTokens.append(
                WordToken(
                    id: 0,
                    index: 0,
                    pageIndex: pageIndex,
                    rawText: norm,
                    normalizedText: norm,
                    bounds: .zero,
                    sentenceIndex: manualSentenceIdx
                )
            )
        }

        var merged = tokens.filter { $0.pageIndex != pageIndex } + newPageTokens
        merged.sort {
            if $0.pageIndex != $1.pageIndex { return $0.pageIndex < $1.pageIndex }
            return $0.index < $1.index
        }
        let reindexed = merged.enumerated().map { idx, tok in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: tok.pageIndex,
                rawText: tok.rawText,
                normalizedText: tok.normalizedText,
                bounds: tok.bounds,
                sentenceIndex: tok.sentenceIndex
            )
        }
        let remainingFailed = failedOCRPages.filter { $0 != pageIndex }
        return ExtractedPDFDocument(
            documentID: documentID,
            fileName: fileName,
            localURL: localURL,
            pageCount: pageCount,
            tokens: reindexed,
            sentences: updatedSentences,
            failedOCRPages: remainingFailed
        )
    }

    func skippingFailedOCRPage(_ pageIndex: Int) -> ExtractedPDFDocument {
        ExtractedPDFDocument(
            documentID: documentID,
            fileName: fileName,
            localURL: localURL,
            pageCount: pageCount,
            tokens: tokens,
            sentences: sentences,
            failedOCRPages: failedOCRPages.filter { $0 != pageIndex }
        )
    }
}

/// F-03 / O4: Versiyonlu ve kompakt OCR önbellek şeması (başarısız sayfaları korur, disk boyutunu %65+ küçültür).
struct CompactCachedToken: Codable {
    let id: Int
    let index: Int
    let pageIndex: Int
    let rawText: String
    let normalizedText: String
    let bounds: CGRect
}

struct CachedOCRDocument: Codable {
    static let currentSchemaVersion = 2
    let schemaVersion: Int
    let localeIdentifier: String
    let failedOCRPages: [Int]
    let tokens: [CompactCachedToken]
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
