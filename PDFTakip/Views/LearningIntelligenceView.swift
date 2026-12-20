import SwiftUI
import Charts

/// t'Lectio Learning Intelligence: Kullanıcının okuma davranışlarını analiz edip
/// tahmini akıcılık/anlama göstergesi, zorlanılan kelimeler, duraklanan sayfalar ve
/// aralıklı tekrar programı sunan ayrı analiz sayfası. (Uygulamanın kendi temasını korur.)
struct LearningIntelligenceView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    private var theme: ReaderTheme { viewModel.settings.theme }
    private var accent: Color { Color.accentColor }

    var body: some View {
        if isEmbedded {
            intelligenceContent
        } else {
            NavigationStack {
                intelligenceContent
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Bitti") { dismiss() }
                        }
                    }
            }
        }
    }

    private var intelligenceContent: some View {
        let report = viewModel.learningReport
        let chartHistory = Array(viewModel.readingHistory.prefix(7).reversed())

        return ScrollView {
                VStack(spacing: 16) {
                    // 1. Haftalık 7 Günlük Okuma Şeridi
                    weeklyStripCard(days: report.last7Days)

                    // 2. Dairesel Tahmini Akıcılık & Anlama Göstergesi
                    comprehensionGaugeCard(report: report)

                    // 3. 3'lü KPI Özet Kartları
                    HStack(spacing: 10) {
                        kpiCard(
                            icon: "book.pages",
                            value: "\(report.totalTrackedPages)",
                            label: "Sayfa"
                        )
                        kpiCard(
                            icon: "speedometer",
                            value: report.wpmTrendPercent == 0
                                ? "\(report.latestWPM)"
                                : (report.wpmTrendPercent > 0 ? "+%\(report.wpmTrendPercent)" : "%\(report.wpmTrendPercent)"),
                            label: report.wpmTrendPercent == 0 ? "Kelime / dk" : "Hız Değişimi"
                        )
                        kpiCard(
                            icon: "clock",
                            value: "\(report.totalTrackedMinutes) dk",
                            label: "Toplam Süre"
                        )
                    }

                    // 4. Okuma Hızı Zaman İçindeki Değişimi (Swift Charts)
                    if !chartHistory.isEmpty {
                        speedChartCard(history: chartHistory)
                    }

                    // 5. Kişiye Özel Öğrenme Önerileri
                    recommendationsCard(items: report.recommendations)

                    // 6. Aralıklı Tekrar Programı (1 - 3 - 7 Gün)
                    reviewProgramCard(words: report.dueReviewWords)

                    // 7. Zorlanılan ve Tekrarlı Öğrenilen Kelimeler
                    wordAnalysisCard(
                        struggled: report.struggledWords,
                        repeated: report.repeatedLookupWords
                    )

                    // 8. En Çok Duraklanan Sayfalar
                    hesitationPagesCard(pages: report.hesitationPages)

                    // Sıfırlama butonu
                    Button(role: .destructive) {
                        viewModel.resetLearningIntelligence()
                    } label: {
                        Label("Davranış Analiz Verilerini Sıfırla", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(theme.secondaryBackgroundColor)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Okuma Gelişimi")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Kart Bileşenleri
    private func weeklyStripCard(days: [(label: String, minutes: Double, hasActivity: Bool)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Son 7 Gün Okuma Düzeni", systemImage: "calendar")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(days.filter(\.hasActivity).count) / 7 gün")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(accent)
            }

            HStack(spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    VStack(spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(day.hasActivity ? accent.opacity(0.18) : theme.backgroundColor)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(day.hasActivity ? accent : theme.secondaryTextColor.opacity(0.25), lineWidth: 1.2)
                                )
                                .frame(height: 38)

                            Image(systemName: day.hasActivity ? "checkmark" : "minus")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(day.hasActivity ? accent : theme.secondaryTextColor.opacity(0.5))
                        }

                        Text(day.label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func comprehensionGaugeCard(report: LearningIntelligenceReport) -> some View {
        let progress = Double(report.estimatedComprehensionPercent) / 100.0
        return VStack(spacing: 14) {
            ZStack {
                Circle()
                    .trim(from: 0.15, to: 0.85)
                    .stroke(theme.secondaryTextColor.opacity(0.2), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .frame(width: 158, height: 158)

                Circle()
                    .trim(from: 0.15, to: 0.15 + (0.70 * progress))
                    .stroke(accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .frame(width: 158, height: 158)

                VStack(spacing: 4) {
                    Text("%\(report.estimatedComprehensionPercent)")
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)
                    Text(report.fluencyLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 115)
                }
            }
            .padding(.top, 4)

            // Şeffaf davranışsal tahmin uyarısı
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.caption)
                    .foregroundStyle(accent)
                    .padding(.top, 2)
                Text("Bu skor kesin bir anlama ölçümü değil; okuma hızınız, sayfa duraklamaları, atlanan kelimeler ve tekrarlı sözlük aramalarınızdan üretilen davranışsal bir tahmindir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func kpiCard(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(accent)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func speedChartCard(history: [ReadingSessionRecord]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Okuma Hızı Değişimi", systemImage: "chart.xyaxis.line")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Chart(history) { item in
                BarMark(
                    x: .value("Tarih", item.date, unit: .day),
                    y: .value("WPM", item.averageWPM)
                )
                .foregroundStyle(accent.opacity(0.35))
                .cornerRadius(6)

                LineMark(
                    x: .value("Tarih", item.date, unit: .day),
                    y: .value("WPM", item.averageWPM)
                )
                .foregroundStyle(accent)
                .lineStyle(StrokeStyle(lineWidth: 2.5))

                PointMark(
                    x: .value("Tarih", item.date, unit: .day),
                    y: .value("WPM", item.averageWPM)
                )
                .foregroundStyle(accent)
            }
            .frame(height: 155)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func recommendationsCard(items: [PersonalRecommendation]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Kişiye Özel Öğrenme Önerileri", systemImage: "lightbulb")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            ForEach(items) { rec in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: rec.iconName)
                        .font(.body)
                        .foregroundStyle(accent)
                        .frame(width: 24)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(rec.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text(rec.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .onTapGesture {
                    if let wordIdx = rec.targetWordIndex {
                        viewModel.jumpToWord(index: wordIdx)
                        dismiss()
                    } else if let pageNum = rec.targetPage,
                              let first = viewModel.extractedDoc?.tokensByPage[pageNum - 1]?.first {
                        viewModel.jumpToWord(index: first.index)
                        dismiss()
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func reviewProgramCard(words: [WordBehaviorMetric]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Aralıklı Tekrar Programı", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(words.count) kelime")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if words.isEmpty {
                Text("Bugün için bekleyen tekrar kelimeniz yok. Yeni kelimeleri inceledikçe 1-3-7 günlük tekrar sırası otomatik oluşur.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(words) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayWord)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Sayfa \(item.pageNumber) • Arama: \(item.lookupCount) • Zorlanma: \(item.skipCount + item.lowConfidenceCount)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Tekrar Ettim") {
                            viewModel.markLearningWordReviewed(wordKey: item.id)
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(accent.opacity(0.15))
                        .foregroundStyle(accent)
                        .clipShape(Capsule())
                    }
                    .padding(10)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func wordAnalysisCard(struggled: [WordBehaviorMetric], repeated: [WordBehaviorMetric]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Zorlanılan ve Tekrarlı İncelenen Kelimeler", systemImage: "text.magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            if struggled.isEmpty && repeated.isEmpty {
                Text("Henüz zorlanılan veya tekrarlı aranan kelime kaydedilmedi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if !repeated.isEmpty {
                    Text("Tekrarlı Öğrenilenler")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(repeated.prefix(5)) { w in
                        wordMetricRow(w, badge: "\(w.lookupCount) kez arandı")
                    }
                }
                if !struggled.isEmpty {
                    Text("Okumada Takılınanlar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(struggled.prefix(5)) { w in
                        wordMetricRow(w, badge: "Sayfa \(w.pageNumber)")
                    }
                }

            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }

    private func wordMetricRow(_ item: WordBehaviorMetric, badge: String) -> some View {
        Button {
            if viewModel.extractedDoc?.documentID == item.documentID {
                viewModel.jumpToWord(index: item.wordIndex)
                dismiss()
            }
        } label: {
            HStack {
                Text(item.displayWord)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
                Text(badge)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(theme.backgroundColor)
                    .foregroundStyle(accent)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }

    private func hesitationPagesCard(pages: [PagePauseMetric]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("En Çok Duraklanan Sayfalar", systemImage: "doc.text.magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            if pages.isEmpty {
                Text("Okuma sırasında 4 saniyeyi aşan sayfa duraklamaları burada listelenir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(pages) { p in
                    Button {
                        if viewModel.extractedDoc?.documentID == p.documentID,
                           let first = viewModel.extractedDoc?.tokensByPage[p.pageNumber - 1]?.first {
                            viewModel.jumpToWord(index: first.index)
                            dismiss()
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sayfa \(p.pageNumber) • \(p.documentName)")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("\(p.pauseCount) duraklama")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(p.totalPauseSeconds)) sn")
                                .font(.caption.bold().monospacedDigit())
                                .foregroundStyle(accent)
                        }
                        .padding(10)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
    }
}
