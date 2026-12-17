import SwiftUI
import UIKit

/// Kelime defteri: listede yalnızca kelime ve kısa anlamı gösterir; dokunulunca detay sayfasını açar.
struct VocabularyNotebookSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    var body: some View {
        if isEmbedded {
            notebookContent
        } else {
            NavigationStack {
                notebookContent
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Kapat") { dismiss() }
                        }
                    }
            }
        }
    }

    private var notebookContent: some View {
        Group {
            if viewModel.vocabularyItems.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text("Kelime Defteriniz Boş")
                        .font(.headline)
                    Text("Odak görünümünde bir kelimeye uzun basarak veya alt çubuktaki AI düğmesiyle kelimeleri notlarıyla buraya kaydedebilirsiniz.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 28)
                }
            } else {
                List {
                    ForEach(viewModel.vocabularyItems) { item in
                        NavigationLink {
                            VocabularyWordDetailView(item: item) {
                                dismiss()
                            }
                            .environment(viewModel)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(item.word)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    Text("S. \(item.pageNumber)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }

                                Text(shortMeaningPreview(for: item))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .onDelete { offsets in
                        viewModel.deleteVocabularyItems(at: offsets)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Kelime Defteri")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ShareLink(
                    item: VocabularyExportDocument(content: viewModel.exportVocabularyText()),
                    preview: SharePreview("tLectio_Kelime_Defteri.txt")
                ) {
                    Label("Dışa Aktar", systemImage: "square.and.arrow.up")
                }
                .disabled(viewModel.vocabularyItems.isEmpty)
            }
        }
    }

    private func shortMeaningPreview(for item: VocabularyItem) -> String {
        let trimmed = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let firstLine = trimmed.components(separatedBy: .newlines).first ?? trimmed
            return firstLine
        }
        return "Anlam ve bağlam detayı için dokunun"
    }
}

/// Kelime Defteri detay sayfası: tam anlam/not, cümle bağlamı, kaynak konum ve belgeye anında dönüş.
private struct VocabularyWordDetailView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    let item: VocabularyItem
    let onDismissSheet: () -> Void

    @State private var showSystemDictionary: Bool = false

    private var cleanWord: String {
        item.word.trimmingCharacters(in: .punctuationCharacters)
    }

    private var isInCurrentDocument: Bool {
        viewModel.extractedDoc?.documentID == item.documentID
    }

    private var shareText: String {
        var lines = [item.word]
        if !item.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Anlam / Not: \(item.note)")
        }
        if !item.sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Bağlam: \(item.sentence)")
        }
        lines.append("Kaynak: \(item.documentName) (Sayfa \(item.pageNumber))")
        return lines.joined(separator: "\n")
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.word)
                        .font(.title2.bold())
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Label("Sayfa \(item.pageNumber)", systemImage: "doc.plaintext")
                        Text("•")
                        Text(item.createdAt, style: .date)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("Anlam ve Kişisel Not") {
                if item.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Bu kelime için henüz anlam veya not eklenmemiş.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text(item.note)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !item.sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Section("Geçtiği Cümle Bağlamı") {
                    Text(item.sentence)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section("Kaynak Belge") {
                LabeledContent("Belge", value: item.documentName)
                LabeledContent("Sayfa", value: "\(item.pageNumber)")
            }

            Section("İşlemler") {
                if isInCurrentDocument {
                    Button {
                        viewModel.jumpToWord(index: item.wordIndex, announce: true)
                        onDismissSheet()
                    } label: {
                        Label("Belgede Bu Kelimeye Git", systemImage: "arrow.uturn.left.circle.fill")
                            .font(.body.weight(.semibold))
                    }
                }

                Button {
                    showSystemDictionary = true
                } label: {
                    Label("iOS Sözlükte Ara", systemImage: "book")
                }

                ShareLink(item: shareText) {
                    Label("Kelime Kartını Paylaş", systemImage: "square.and.arrow.up")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(cleanWord.isEmpty ? "Kelime Detayı" : cleanWord)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSystemDictionary) {
            SystemDictionaryView(term: cleanWord)
        }
    }
}

struct AddVocabularyNoteSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    let token: WordToken
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var noteText: String = ""
    @State private var aiExplanation: String?
    @State private var aiError: String?
    @State private var isLoadingAI: Bool = false
    @State private var showSystemDictionary: Bool = false

    private var cleanWord: String {
        token.rawText.trimmingCharacters(in: .punctuationCharacters)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Seçilen Kelime ve Bağlam") {
                    Text(cleanWord)
                        .font(.title3.bold())
                    Text(viewModel.sentenceContext(for: token))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section("Yapay Zekâ Anlam Açıklaması (Gemini)") {
                    if isLoadingAI {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Cümle bağlamına göre anlamı çıkarılıyor...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else if let explanation = aiExplanation {
                        Text(explanation)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            noteText = explanation
                        } label: {
                            Label("Bu Açıklamayı Notuma Aktar", systemImage: "text.insert")
                        }
                    } else if let err = aiError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        fetchAI()
                    } label: {
                        Label(aiExplanation == nil ? "Yapay Zekâ ile Açıkla" : "Yeniden Açıkla", systemImage: "sparkles")
                    }
                    .disabled(isLoadingAI)

                    Button {
                        showSystemDictionary = true
                    } label: {
                        Label("iOS Sözlükte Ara", systemImage: "book")
                    }
                }

                Section("Kişisel Notunuz") {
                    TextField("Anlamı, telaffuzu veya hatırlatma notu...", text: $noteText, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle("Kelime Anlamı ve Defter")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if viewModel.settings.autoFetchAIMeaning && viewModel.hasGeminiKey && aiExplanation == nil {
                    fetchAI()
                }
            }
            .sheet(isPresented: $showSystemDictionary) {
                SystemDictionaryView(term: cleanWord)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        let finalNote = noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? (aiExplanation ?? "")
                            : noteText
                        onSave(finalNote)
                        dismiss()
                    }
                }
            }
        }
    }

    private func fetchAI() {
        isLoadingAI = true
        aiError = nil
        Task {
            do {
                let result = try await viewModel.explainWordWithAI(token)
                await MainActor.run {
                    aiExplanation = result
                    isLoadingAI = false
                }
            } catch {
                await MainActor.run {
                    aiError = error.localizedDescription
                    isLoadingAI = false
                }
            }
        }
    }
}

/// İnternetsiz ve API anahtarsız çalışan iOS yerleşik sistem sözlüğü köprüsü.
struct SystemDictionaryView: UIViewControllerRepresentable {
    let term: String

    func makeUIViewController(context: Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term: term)
    }

    func updateUIViewController(_ uiViewController: UIReferenceLibraryViewController, context: Context) {}
}
