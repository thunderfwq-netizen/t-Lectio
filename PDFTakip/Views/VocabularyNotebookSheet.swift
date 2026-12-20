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
                            Button("Bitti") { dismiss() }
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
                    Text("Odak görünümünde bir kelimeye uzun basarak veya alt çubuktaki açıklama düğmesiyle kelimeleri notlarıyla buraya kaydedebilirsiniz.")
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
                                    Text("Sayfa \(item.pageNumber)")
                                        .font(.caption.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(Color.accentColor)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.accentColor.opacity(0.12), in: Capsule())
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
                    Label("Sözlükte Ara", systemImage: "book")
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
    @State private var copiedToNoteFeedback: Bool = false

    private var cleanWord: String {
        token.rawText.trimmingCharacters(in: .punctuationCharacters)
    }

    private var contextSentence: String {
        viewModel.sentenceContext(for: token)
    }

    private struct ParsedMeaningRow: Identifiable {
        let id = UUID()
        let label: String
        let value: String
    }

    /// Yapay zekâ yanıtındaki "• Başlık: İçerik" satırlarını yapılandırılmış satırlara ayırır.
    private var parsedMeaningRows: [ParsedMeaningRow] {
        guard let raw = aiExplanation else { return [] }
        let lines = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var rows: [ParsedMeaningRow] = []
        for line in lines {
            var cleaned = line
            for prefix in ["•", "-", "*", "–", "—"] {
                if cleaned.hasPrefix(prefix) {
                    cleaned = String(cleaned.dropFirst(prefix.count))
                        .trimmingCharacters(in: .whitespaces)
                    break
                }
            }
            cleaned = cleaned.replacingOccurrences(of: "**", with: "")
            if let colonIdx = cleaned.firstIndex(of: ":") {
                let label = String(cleaned[..<colonIdx]).trimmingCharacters(in: .whitespaces)
                let value = String(cleaned[cleaned.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                if !label.isEmpty && !value.isEmpty && label.count <= 36 {
                    rows.append(ParsedMeaningRow(label: label, value: value))
                    continue
                }
            }
            if !rows.isEmpty {
                let last = rows.removeLast()
                rows.append(ParsedMeaningRow(label: last.label, value: last.value + " " + cleaned))
            }
        }
        return rows
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    wordHeroCard
                    aiExplanationCard
                    personalNoteCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Kelime Anlamı")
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
                    .fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: - Kart 1: Seçilen Kelime ve Bağlam
    private var wordHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text("SEÇİLEN KELİME")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .tracking(0.8)

                Spacer()

                Text("SAYFA \(token.pageIndex + 1)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.06))
                    )
            }

            Text(cleanWord.isEmpty ? token.rawText : cleanWord)
                .font(.system(size: 28, weight: .bold, design: .default))
                .foregroundStyle(.primary)
                .textSelection(.enabled)

            if !contextSentence.isEmpty {
                Divider()
                    .opacity(0.5)

                HStack(alignment: .top, spacing: 10) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color.accentColor.opacity(0.55))
                        .frame(width: 2.5)

                    Text(contextSentence)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(softIndustrialCardBackground)
    }

    // MARK: - Kart 2: Yapay Zekâ Açıklaması
    private var aiExplanationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )

                Text("BAĞLAMSAL AÇIKLAMA")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .tracking(0.8)

                Spacer()

                aiStatusPill
            }

            if isLoadingAI {
                HStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Cümle bağlamına göre anlam çıkarılıyor...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            } else if let explanation = aiExplanation {
                let rows = parsedMeaningRows
                if !rows.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            if index > 0 {
                                Divider()
                                    .opacity(0.45)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.label.uppercased(with: Locale(identifier: "tr_TR")))
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .tracking(0.6)

                                Text(row.value)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemGroupedBackground).opacity(0.75))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.75)
                            )
                    )
                } else {
                    Text(explanation)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            } else if let err = aiError {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(.top, 2)
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.orange.opacity(0.09))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.orange.opacity(0.22), lineWidth: 0.75)
                        )
                )
            } else {
                Text("Bu kelimenin cümle içindeki anlamını görmek için aşağıdaki butona dokun.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
                .opacity(0.5)

            VStack(spacing: 8) {
                if let explanation = aiExplanation {
                    Button {
                        noteText = explanation
                        copiedToNoteFeedback = true
                        if viewModel.settings.hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedToNoteFeedback = false
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: copiedToNoteFeedback ? "checkmark.circle.fill" : "text.insert")
                                .font(.subheadline.weight(.semibold))
                            Text(copiedToNoteFeedback ? "Notuna Aktarıldı" : "Açıklamayı Notuma Aktar")
                                .font(.subheadline.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(copiedToNoteFeedback ? Color.green.opacity(0.14) : Color.accentColor.opacity(0.12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(
                                            copiedToNoteFeedback ? Color.green.opacity(0.32) : Color.accentColor.opacity(0.28),
                                            lineWidth: 0.75
                                        )
                                )
                        )
                        .foregroundStyle(copiedToNoteFeedback ? Color.green : Color.accentColor)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Button {
                        fetchAI()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.caption.weight(.semibold))
                            Text(aiExplanation == nil ? "Anlamını Açıkla" : "Yeniden Açıkla")
                                .font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(softIndustrialPillBackground)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoadingAI)
                    .opacity(isLoadingAI ? 0.5 : 1)

                    Button {
                        showSystemDictionary = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "book")
                                .font(.caption.weight(.semibold))
                            Text("Sözlükte Ara")
                                .font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(softIndustrialPillBackground)
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(softIndustrialCardBackground)
    }

    @ViewBuilder
    private var aiStatusPill: some View {
        if isLoadingAI {
            Text("ANALİZ")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.orange)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.orange.opacity(0.12)))
        } else if aiExplanation != nil {
            Text("HAZIR")
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.green)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.green.opacity(0.12)))
        }
    }

    // MARK: - Kart 3: Kişisel Not
    private var personalNoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("KİŞİSEL NOT")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .tracking(0.8)

                Spacer()

                if !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("\(noteText.count) karakter")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }

            TextField("Anlamı, telaffuzu veya hatırlatma notu...", text: $noteText, axis: .vertical)
                .font(.subheadline)
                .lineLimit(4...8)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground).opacity(0.8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                        )
                )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(softIndustrialCardBackground)
    }

    private var softIndustrialCardBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
            )
    }

    private var softIndustrialPillBackground: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.primary.opacity(0.05))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.75)
            )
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
