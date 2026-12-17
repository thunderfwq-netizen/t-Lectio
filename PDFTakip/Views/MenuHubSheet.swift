import SwiftUI

/// Analiz, kelime defteri ve ayarlar arasında tek NavigationStack ile akıcı geçiş sunan sade menü merkezi.
struct MenuHubSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let doc = viewModel.extractedDoc {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(doc.fileName)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 12) {
                                Label("Sayfa \(viewModel.currentPageDisplay)", systemImage: "doc.plaintext")
                                Text("•")
                                Text("%\(Int(viewModel.progressPercentage * 100))")
                                if viewModel.stats.wordsPerMinute > 0 {
                                    Text("•")
                                    Text("\(viewModel.stats.wordsPerMinute) WPM")
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        }
                        .padding(.vertical, 2)
                    } header: {
                        Text("Aktif Belge")
                    }
                }

                Section("Analiz ve Öğrenme") {
                    NavigationLink {
                        SessionReportSheet(isEmbedded: true)
                            .environment(viewModel)
                    } label: {
                        menuRow(
                            title: "Oturum Raporu",
                            subtitle: "Hız, güven puanı, atlanan kelimeler ve geçmiş",
                            icon: "chart.bar.xaxis",
                            tint: .accentColor
                        )
                    }

                    NavigationLink {
                        LearningIntelligenceView(isEmbedded: true)
                            .environment(viewModel)
                    } label: {
                        menuRow(
                            title: "Learning Intelligence",
                            subtitle: "Akıcılık tahmini, aralıklı tekrar ve öneriler",
                            icon: "brain.head.profile",
                            tint: .teal
                        )
                    }

                    NavigationLink {
                        VocabularyNotebookSheet(isEmbedded: true)
                            .environment(viewModel)
                    } label: {
                        menuRow(
                            title: "Kelime Defteri",
                            subtitle: viewModel.vocabularyItems.isEmpty
                                ? "Kaydedilen kelimeler ve AI notları"
                                : "\(viewModel.vocabularyItems.count) kayıtlı kelime",
                            icon: "bookmark.fill",
                            tint: .orange
                        )
                    }
                }

                Section("Yapılandırma") {
                    NavigationLink {
                        SettingsSheet(isEmbedded: true)
                            .environment(viewModel)
                    } label: {
                        menuRow(
                            title: "Ayarlar",
                            subtitle: "Ses motoru, tema, uyarılar ve gelişmiş seçenekler",
                            icon: "gearshape.fill",
                            tint: .secondary
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Analiz ve Araçlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    private func menuRow(title: String, subtitle: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}
