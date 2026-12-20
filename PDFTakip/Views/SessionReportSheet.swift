import SwiftUI
import Charts

struct SessionReportSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    private var recentChartHistory: [ReadingSessionRecord] {
        Array(viewModel.readingHistory.prefix(7).reversed())
    }

    var body: some View {
        if isEmbedded {
            reportList
        } else {
            NavigationStack {
                reportList
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Bitti") { dismiss() }
                        }
                    }
            }
        }
    }

    private var reportList: some View {
        List {
                Section("Canlı Okuma İstatistikleri") {
                    LabeledContent("Okuma Hızı", value: "\(viewModel.stats.wordsPerMinute) kelime/dk")
                    LabeledContent("Okunan Kelime", value: "\(viewModel.stats.wordsReadInSession)")
                    LabeledContent("Geçen Süre", value: viewModel.stats.formattedDuration)
                    LabeledContent("İlerleme", value: "%\(Int(viewModel.progressPercentage * 100)) • Sayfa \(viewModel.currentPageDisplay)")
                    LabeledContent("Akıcılık", value: "%\(Int((viewModel.stats.averageMatchConfidence * 100).rounded()))")
                }

                if !recentChartHistory.isEmpty {
                    Section("Son Oturumlar Okuma Hızı") {
                        Chart(recentChartHistory) { record in
                            BarMark(
                                x: .value("Tarih", record.date, unit: .day),
                                y: .value("WPM", record.averageWPM)
                            )
                            .foregroundStyle(Color.accentColor.gradient)
                            .cornerRadius(6)
                        }
                        .frame(height: 150)
                        .padding(.vertical, 6)
                    }
                }



                Section("Atlanan Kelimeler (\(viewModel.stats.skippedIndices.count))") {
                    if viewModel.stats.skippedIndices.isEmpty {
                        Text("Henüz atlanan kelime yok.")
                            .foregroundStyle(.secondary)
                    } else if let tokens = viewModel.extractedDoc?.tokens {
                        ForEach(viewModel.stats.skippedIndices, id: \.self) { idx in
                            if idx < tokens.count {
                                let token = tokens[idx]
                                Button {
                                    viewModel.jumpToWord(index: token.index)
                                    dismiss()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(token.rawText)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text(viewModel.sentenceContext(for: token))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                        Spacer()
                                        Text("Sayfa \(token.pageIndex + 1)")
                                            .font(.caption.monospacedDigit())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.accentColor.opacity(0.15))
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                    }
                }

                Section("Kalıcı Okuma Geçmişi (\(viewModel.readingHistory.count))") {
                    if viewModel.readingHistory.isEmpty {
                        Text("Oturumu durdurduğunuzda okuma kaydınız buraya otomatik eklenir.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.readingHistory.prefix(15)) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(record.documentName)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Text("\(record.averageWPM) kelime/dk")
                                        .font(.caption.bold().monospacedDigit())
                                        .foregroundStyle(Color.accentColor)
                                }
                                HStack {
                                    Text("Sayfa \(record.startPage)-\(record.endPage) • \(record.wordsRead) kelime • Akıcılık %\(Int((record.averageConfidence * 100).rounded()))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(record.date, style: .date)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        viewModel.resetSessionStats()
                    } label: {
                        Label("Mevcut Oturum İstatistiklerini Sıfırla", systemImage: "arrow.counterclockwise")
                    }

                    if !viewModel.readingHistory.isEmpty {
                        Button(role: .destructive) {
                            viewModel.clearReadingHistory()
                        } label: {
                            Label("Tüm Okuma Geçmişini Temizle", systemImage: "trash")
                        }
                    }
                }
            }
        .listStyle(.insetGrouped)
        .navigationTitle("Oturum Raporu")
        .navigationBarTitleDisplayMode(.inline)
    }
}
