import SwiftUI
import UIKit

/// Gizli 5-dokunuşla açılan, okuma alanını kapatmayan, sürüklenebilir ultra-ince endüstriyel teşhis şeridi.
/// Varsayılan olarak kapalıdır; kapalıyken ekranda ve bellekte hiçbir iz bırakmaz.
struct StealthDiagnosticsHUD: View {
    var viewModel: ReaderViewModel
    @State private var monitor = LiveDiagnosticsMonitor()

    @State private var isExpanded = false
    @State private var copiedConfirmation = false
    @State private var showBenchmarkSheet = false
    @State private var dragOffset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero
    @AppStorage("tlectio.hud.scale") private var hudScale: Double = 1.0

    private var healthColor: Color {
        switch monitor.healthLevel {
        case 2: return Color(red: 1.0, green: 0.24, blue: 0.56)
        case 1: return Color(red: 1.0, green: 0.72, blue: 0.0)
        default: return Color(red: 0.22, green: 0.96, blue: 0.48)
        }
    }

    private var shortEngineTag: String {
        switch viewModel.settings.sttEngine {
        case .deepgramCloud: return "DG-EU"
        case .appleAnalyzer: return "AP-26"
        case .appleSpeech: return "AP-STT"
        case .speechmatics: return "SM-RT"
        case .assemblyAI: return "AAI-3"
        case .googleCloudSTT: return "GCP-ST"
        case .gladia: return "GLD-EU"
        case .azureSpeech: return "AZ-STT"
        case .elevenLabsScribe: return "EL-SCR"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isExpanded {
                expandedDrawer
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .topLeading)))
            } else {
                compactPill
                    .accessibilityIdentifier("stealthDiagnosticsHUD")
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .topLeading)))
            }
        }
        .scaleEffect(hudScale, anchor: .topLeading)
        .offset(x: committedOffset.width + dragOffset.width, y: committedOffset.height + dragOffset.height)
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    let screen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen.bounds ?? CGRect(x: 0, y: 0, width: 393, height: 852)
                    let activeWidth: CGFloat = isExpanded ? 248 : 176
                    let maxX = max(0, screen.width - activeWidth - 24)
                    let maxY = max(0, screen.height - 220)
                    committedOffset.width = max(0, min(maxX, committedOffset.width + value.translation.width))
                    committedOffset.height = max(0, min(maxY, committedOffset.height + value.translation.height))
                    dragOffset = .zero
                }
        )
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isExpanded)
        .onAppear {
            monitor.setEnabled(true)
        }
        .onDisappear {
            monitor.setEnabled(false)
        }
        .sheet(isPresented: $showBenchmarkSheet) {
            StealthDeviceBenchmarkSheet(viewModel: viewModel, monitor: monitor)
        }
    }

    private var compactPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(healthColor)
                .frame(width: 6, height: 6)
                .shadow(color: healthColor.opacity(0.75), radius: 3)

            Text(String(format: "%.0fMB", monitor.currentMemoryMB))
                .foregroundStyle(.primary)

            Text("·")
                .foregroundStyle(Color.secondary.opacity(0.6))

            Text("\(monitor.currentFPS)fps")
                .foregroundStyle(.primary)

            Text("·")
                .foregroundStyle(Color.secondary.opacity(0.6))

            Text("H:\(monitor.hitchCount)")
                .foregroundStyle(monitor.hitchCount > 0 ? .orange : .secondary)

            Text("·")
                .foregroundStyle(Color.secondary.opacity(0.6))

            Text(shortEngineTag)
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 10, weight: .semibold, design: .monospaced).monospacedDigit())
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(healthColor.opacity(0.35), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .opacity(0.84)
        .contentShape(Capsule())
        .onTapGesture {
            triggerHaptic(.light)
            let screenW = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen.bounds.width ?? 393
            let maxExpandedX = max(0, screenW - 248 - 24)
            if committedOffset.width > maxExpandedX {
                committedOffset.width = maxExpandedX
            }
            isExpanded = true
        }
        .onLongPressGesture(minimumDuration: 0.6) {
            hideHUD()
        }
        .accessibilityLabel("Gizli teşhis şeridi, genişletmek için dokun, gizlemek için basılı tut")
    }

    private var expandedDrawer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(healthColor)
                    .frame(width: 7, height: 7)
                Text("TELEMETRİ")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Button {
                        triggerHaptic(.light)
                        hudScale = max(0.75, (hudScale - 0.15 * 1.0))
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(hudScale <= 0.76 ? Color.secondary.opacity(0.35) : .secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(hudScale <= 0.76)

                    Text("\(Int(round(hudScale * 100)))%")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 26)

                    Button {
                        triggerHaptic(.light)
                        hudScale = min(1.30, (hudScale + 0.15 * 1.0))
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(hudScale >= 1.29 ? Color.secondary.opacity(0.35) : .secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(hudScale >= 1.29)
                }
                Text(formatUptime(monitor.sessionUptimeSeconds))
                    .font(.system(size: 10, weight: .medium, design: .monospaced).monospacedDigit())
                    .foregroundStyle(.secondary)
                Button {
                    triggerHaptic(.light)
                    isExpanded = false
                } label: {
                    Image(systemName: "chevron.up.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Divider().opacity(0.35)

            VStack(alignment: .leading, spacing: 4) {
                metricRow("RAM", String(format: "%.1f MB  (Pik %.1f · +%.1f)", monitor.currentMemoryMB, monitor.peakMemoryMB, monitor.memoryDeltaMB))
                metricRow("KARE", "\(monitor.currentFPS) FPS  (Hitch \(monitor.hitchCount) · Max \(String(format: "%.0fms", monitor.maxFrameMs)))")
                metricRow("ISI", "\(monitor.thermalLabel)\(monitor.isLowPowerMode ? " · Düşük Güç" : "")")
                metricRow("MOTOR", "\(shortEngineTag) · \(viewModel.settings.speechTolerance.displayName) · \(viewModel.isListening ? "Canlı" : "Beklemede")")
                metricRow("HIZ", String(format: "Eşl %.2f · UI %.2f ms · %%%.0f", viewModel.matcher.averageMatchLatencyMs, viewModel.averagePipelineLatencyMs, viewModel.matcher.rollingMatchConfidence * 100.0))
                metricRow("KORUMA", "Kısmi \(viewModel.matcher.partialJumpGuardsCount) · Red \(viewModel.matcher.rejectedFalseMatchesCount) · Önb \(viewModel.matcher.cacheHitCount)")
                metricRow("AI", viewModel.lastTurnAIDiagnostic)
                if let doc = viewModel.extractedDoc {
                    metricRow("PDF", "\(doc.pageCount) syf · \(doc.tokens.count) kel · \(doc.sentences.count) cümle · #\(viewModel.currentWordIndex)")
                }
            }

            Divider().opacity(0.35)

            HStack(spacing: 8) {
                Button {
                    triggerHaptic(.light)
                    monitor.resetCounters()
                } label: {
                    Text("Sıfırla")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    copySnapshot()
                } label: {
                    Text(copiedConfirmation ? "Kopyalandı" : "JSON Kopyala")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(copiedConfirmation ? .green : .accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    triggerHaptic(.light)
                    showBenchmarkSheet = true
                } label: {
                    Text("Testler")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.purple.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                Button {
                    hideHUD()
                } label: {
                    Text("Gizle")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(11)
        .frame(width: 248)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(healthColor.opacity(0.38), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
    }

    private func metricRow(_ key: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(key)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .leading)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }

    private func copySnapshot() {
        let json = monitor.buildTelemetryJSON(
            engineName: viewModel.settings.sttEngine.rawValue,
            toleranceName: viewModel.settings.speechTolerance.displayName,
            isListening: viewModel.isListening,
            tokenCount: viewModel.extractedDoc?.tokens.count ?? 0,
            currentWordIndex: viewModel.currentWordIndex,
            pageCount: viewModel.extractedDoc?.pageCount ?? 0,
            statusBanner: viewModel.statusBanner
        )
        UIPasteboard.general.string = json
        triggerHaptic(.medium)
        copiedConfirmation = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            copiedConfirmation = false
        }
    }

    private func hideHUD() {
        triggerHaptic(.medium)
        var updated = viewModel.settings
        updated.showHiddenDiagnosticsHUD = false
        viewModel.updateSettings(updated)
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard viewModel.settings.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func formatUptime(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
