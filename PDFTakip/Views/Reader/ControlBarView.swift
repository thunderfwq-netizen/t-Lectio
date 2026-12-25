import SwiftUI
import UIKit

/// PDF içeriğinin üzerinde süzülen, tek elle erişilebilen buzlu cam (.ultraThinMaterial) kontrol kapsülü.
struct ControlBarView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var useFlatChrome: Bool = false
    var flatChromeFill: Color = Color(uiColor: .secondarySystemBackground).opacity(0.95)
    let onOpenPageJump: () -> Void

    private var shouldShowStatusPill: Bool {
        viewModel.isImportingPDF
            || viewModel.isListening
            || viewModel.isSimulating
            || viewModel.isOffTextSpeechDetected
    }

    var body: some View {
        VStack(spacing: 8) {
            if shouldShowStatusPill {
                statusPillView
            }
            mainCapsuleView
        }
        .padding(.bottom, 8)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: shouldShowStatusPill)
    }

    @ViewBuilder
    private var statusPillView: some View {
        HStack(spacing: 8) {
            if viewModel.isListening {
                audioLevelMeter
            } else if viewModel.isImportingPDF {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Image(systemName: viewModel.isOffTextSpeechDetected ? "person.wave.2" : "play.circle.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(viewModel.isOffTextSpeechDetected ? Color.orange : Color.accentColor)
            }

            Text(viewModel.statusBanner)
                .font(.caption.weight(.medium))
                .foregroundStyle(viewModel.isOffTextSpeechDetected ? Color.orange : Color.primary)
                .lineLimit(1)
                .truncationMode(.tail)

            if viewModel.isListening || viewModel.isSimulating {
                Spacer(minLength: 4)
                Text("\(viewModel.stats.wordsPerMinute) WPM")
                    .font(.caption2.bold().monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(useFlatChrome ? 0.14 : 0.08), lineWidth: useFlatChrome ? 0.6 : 0.5)
        )
        .padding(.horizontal, 16)
        .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
    }

    private var mainCapsuleView: some View {
        VStack(spacing: 6) {
            ProgressView(value: viewModel.progressPercentage)
                .tint(viewModel.settings.highlightColor.swiftUIColor)
                .scaleEffect(x: 1, y: 0.75, anchor: .center)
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
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(
            useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.primary.opacity(useFlatChrome ? 0.14 : 0.10), lineWidth: useFlatChrome ? 0.6 : 0.5)
        )
        .shadow(color: .black.opacity(useFlatChrome ? 0.08 : 0.12), radius: useFlatChrome ? 4 : 14, y: useFlatChrome ? 2 : 6)
        .padding(.horizontal, 16)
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
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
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
                .frame(minWidth: 56, minHeight: 44)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.06), in: Capsule())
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
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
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
                .background(Color.primary.opacity(0.06), in: Circle())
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
                    viewModel.isSimulating ? Color.orange : Color.primary.opacity(0.06),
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
                    .animation(reduceMotion ? nil : .linear(duration: 0.08), value: viewModel.audioInputLevel)
            }
        }
        .frame(width: 24, height: 5)
        .accessibilityHidden(true)
    }
}
