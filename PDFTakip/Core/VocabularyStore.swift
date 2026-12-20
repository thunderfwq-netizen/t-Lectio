import Foundation

/// Kişisel kelime defteri kalıcılığı, dışa aktarma ve Gemini AI kelime anlamı servisini yöneten bağımsız modül.
@MainActor
final class VocabularyStore {
    private let persistence: PersistenceStore
    private let aiService = AIWordMeaningService()

    private static let exportDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.locale = Locale(identifier: "tr_TR")
        return f
    }()

    init(persistence: PersistenceStore) {
        self.persistence = persistence
    }

    func loadAll() -> [VocabularyItem] {
        persistence.loadVocabulary()
    }

    func add(token: WordToken, note: String, document: ExtractedPDFDocument, currentItems: [VocabularyItem]) -> [VocabularyItem] {
        var updated = currentItems
        let item = VocabularyItem(
            documentID: document.documentID,
            documentName: document.fileName,
            word: token.rawText,
            sentence: document.sentenceContext(for: token),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            pageNumber: token.pageIndex + 1,
            wordIndex: token.index
        )
        updated.insert(item, at: 0)
        persistence.saveVocabulary(updated)
        return updated
    }

    func delete(at offsets: IndexSet, currentItems: [VocabularyItem]) -> [VocabularyItem] {
        var updated = currentItems
        updated.remove(atOffsets: offsets)
        persistence.saveVocabulary(updated)
        return updated
    }

    func explainWithAI(token: WordToken, inSentence sentence: String) async throws -> String {
        try await aiService.explainWord(token.rawText, inSentence: sentence)
    }

    func exportText(items: [VocabularyItem]) -> String {
        guard !items.isEmpty else {
            return "t'Lectio Kelime Defteri şu an boş."
        }
        let formatter = Self.exportDateFormatter
        var lines: [String] = ["=== t'Lectio Kişisel Kelime Defteri ===", ""]
        for item in items {
            lines.append("Kelime: \(item.word)")
            lines.append("Belge: \(item.documentName) (Sayfa \(item.pageNumber))")
            lines.append("Bağlam: \(item.sentence)")
            if !item.note.isEmpty {
                lines.append("Not: \(item.note)")
            }
            lines.append("Tarih: \(formatter.string(from: item.createdAt))")
            lines.append("----------------------------------------")
        }
        return lines.joined(separator: "\n")
    }
}
