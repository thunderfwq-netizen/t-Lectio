import Foundation

/// Kütüphanede kalıcı olarak saklanan her bir PDF dosyasının meta verisi ve son kalınan sayfa/kelime konumu.
struct LibraryDocumentItem: Codable, Identifiable, Equatable {
    var id: String { documentID }

    let documentID: String
    let fileName: String
    let relativePath: String
    let pageCount: Int
    let totalWordCount: Int
    let addedAt: Date
    var lastOpenedAt: Date
    var currentPageIndex: Int
    var currentWordIndex: Int
    var currentWordPreview: String

    var displayTitle: String {
        if fileName.lowercased().hasSuffix(".pdf") {
            return String(fileName.dropLast(4))
        }
        return fileName
    }

    var resolvedURL: URL {
        let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docsDir.appendingPathComponent(relativePath)
    }

    var progressFraction: Double {
        guard totalWordCount > 0 else { return 0 }
        return min(1.0, max(0.0, Double(currentWordIndex + 1) / Double(totalWordCount)))
    }

    var progressPercent: Int {
        Int((progressFraction * 100.0).rounded())
    }
}
