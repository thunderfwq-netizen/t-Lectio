import SwiftUI

/// PDF ve Odak içeriğinin altında konumlanan, yüksek kontrastlı buzlu cam kontrol dock'u.
struct ControlBarView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    let onOpenPageJump: () -> Void

    private var shouldShowLiveStatusRow: Bool {
        viewModel.isImportingPDF
            || viewModel.isListening
            || viewModel.isSimulating
            || viewModel.isOffTextSpeechDetected
    }

    private var liveStatusColor: Color {
        if viewModel.isImportingPDF {
            return Color.accentColor
        }
        if viewModel.isOffTextSpeechDetected {
            return Color.orange
        }
        if viewModel.isListening {
            return Color.green
        }
        if viewModel.isSimulating {
            return Color.orange
        }
        return Color.secondary
    }

    private var liveStatusText: String {
        if viewModel.isImportingPDF {
            return "Belge hazırlanıyor..."
        }
        if viewModel.isOffTextSpeechDetected {
            return "Metin dışı konuşma • Bekleniyor"
        }
        if viewModel.isListening {
            if viewModel.stats.wordsPerMinute > 0 {
                return "Dinleniyor • \(viewModel.stats.wordsPerMinute) kelime/dk"
            }
            return "Dinleniyor"
        }
        if viewModel.isSimulating {
            if viewModel.stats.wordsPerMinute > 0 {
                return "Demo okuma • \(viewModel.stats.wordsPerMinute) kelime/dk"
            }
            return "Demo okuma"
        }
        return "Hazır"
    }

    var body: some View {
        mainCapsuleView
            .padding(.bottom, 8)
            .animation(.easeInOut(duration: 0.2), value: shouldShowLiveStatusRow)
    }

    private var mainCapsuleView: some View {
        VStack(spacing: 8) {
            if shouldShowLiveStatusRow {
                integratedStatusStrip
            }

            ProgressView(value: viewModel.progressPercentage)
                .tint(viewModel.settings.highlightColor.swiftUIColor)
                .scaleEffect(x: 1, y: 0.8, anchor: .center)
                .padding(.horizontal, 14)
                .accessibilityLabel("Okuma ilerlemesi")
                .accessibilityValue("Yüzde \(Int(viewModel.progressPercentage * 100))")

            HStack(spacing: 8) {
                pageOrCancelButton
                listenToggleButton
                aiLookupButton
                demoToggleButton
            }
            .padding(.horizontal, 10)
        }
        .padding(.top, shouldShowLiveStatusRow ? 10 : 8)
        .padding(.bottom, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
        .padding(.horizontal, 16)
    }

    private var integratedStatusStrip: some View {
        HStack(spacing: 8) {
            if viewModel.isImportingPDF {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Circle()
                    .fill(liveStatusColor)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
            }

            Text(liveStatusText)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(viewModel.isOffTextSpeechDetected ? Color.orange : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            if viewModel.isListening {
                audioLevelMeter
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Color(.secondarySystemBackground).opacity(0.85))
                .overlay(
                    Capsule()
                        .strokeBorder(liveStatusColor.opacity(0.28), lineWidth: 0.75)
                )
        )
        .padding(.horizontal, 10)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(liveStatusText)
    }

    @ViewBuilder
    private var pageOrCancelButton: some View {
        if viewModel.isImportingPDF {
            Button(role: .destructive) {
                viewModel.cancelPDFImport()
            } label: {
                Label("İptal", systemImage: "xmark")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 12)
                    .background(Color.red.opacity(0.14), in: Capsule())
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                onOpenPageJump()
            } label: {
                VStack(spacing: 1) {
                    Text(viewModel.currentPageDisplay)
                        .font(.caption.bold().monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("%\(Int(viewModel.progressPercentage * 100))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(minWidth: 58, minHeight: 44)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.extractedDoc == nil)
            .opacity(viewModel.extractedDoc == nil ? 0.45 : 1)
            .accessibilityLabel("Sayfa \(viewModel.currentPageDisplay), yüzde \(Int(viewModel.progressPercentage * 100))")
            .accessibilityHint("Sayfa atlama penceresini açar")
        }
    }

    private var listenToggleButton: some View {
        Button {
            viewModel.toggleListening()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: viewModel.isListening ? "stop.fill" : "mic.fill")
                    .font(.subheadline.weight(.semibold))
                Text(viewModel.isListening ? "Durdur" : "Başlat")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(viewModel.isListening ? Color.red : Color.accentColor, in: Capsule())
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .layoutPriority(1)
        .disabled(viewModel.extractedDoc == nil)
        .opacity(viewModel.extractedDoc == nil ? 0.45 : 1)
        .accessibilityLabel(viewModel.isListening ? "Sesli takibi durdur" : "Sesli takibi başlat")
        .accessibilityHint("Mikrofonla canlı PDF takibini açıp kapatır")
    }

    private var aiLookupButton: some View {
        Button {
            viewModel.openAIWordLookupForActiveWord()
        } label: {
            Image(systemName: "sparkles")
                .font(.subheadline.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Color.primary.opacity(0.08), in: Circle())
                .contentShape(Circle())
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.activeToken == nil)
        .opacity(viewModel.activeToken == nil ? 0.4 : 1)
        .accessibilityLabel("Aktif Kelime Anlamı")
    }

    private var demoToggleButton: some View {
        Button {
            viewModel.toggleSimulation()
        } label: {
            Image(systemName: viewModel.isSimulating ? "pause.fill" : "hare.fill")
                .font(.subheadline.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(
                    viewModel.isSimulating ? Color.orange : Color.primary.opacity(0.08),
                    in: Circle()
                )
                .foregroundStyle(viewModel.isSimulating ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.extractedDoc == nil)
        .opacity(viewModel.extractedDoc == nil ? 0.4 : 1)
        .accessibilityLabel(viewModel.isSimulating ? "Demo okumayı durdur" : "Demo okuma başlat")
        .accessibilityHint("Mikrofon olmadan otomatik demo okuma akışını başlatır veya durdurur")
    }

    private var audioLevelMeter: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.25))
                Capsule()
                    .fill(viewModel.audioInputLevel > 0.15 ? Color.green : Color.orange)
                    .frame(width: max(4, geo.size.width * CGFloat(viewModel.audioInputLevel)))
                    .animation(.linear(duration: 0.08), value: viewModel.audioInputLevel)
            }
        }
        .frame(width: 28, height: 5)
        .accessibilityHidden(true)
    }
}
