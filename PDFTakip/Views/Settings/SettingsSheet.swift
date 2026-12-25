import SwiftUI
import UIKit

/// Kategorize edilmiş, mantıklı sıralanmış ve görsel önizlemeli iOS Ayarlar ekranı.
struct SettingsSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    @State private var draftSettings: AppSettings = AppSettings()
    @State private var secretTapCount: Int = 0
    @State private var lastSecretTapTime: Date = .distantPast
    @State private var showAmphitheaterCloudAlert: Bool = false

    private var amphitheaterCloudDisclosureMessage: String {
        var targets: [String] = []
        if viewModel.hasDeepgramKey { targets.append("Deepgram bulut ses motoruna") }
        if viewModel.hasAnyTurnAIKey { targets.append("yapay zekâ sıra uyarısı analizine") }
        let targetText = targets.joined(separator: " ve ")
        return "Büyük Amfi Modu açıldığında kayıtlı API anahtarınız bulunduğu için canlı ses/metin akışı \(targetText) yönlendirilecektir. Onaylıyor musunuz?"
    }

    var body: some View {
        if isEmbedded {
            settingsForm
        } else {
            NavigationStack {
                settingsForm
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Bitti") { dismiss() }
                                .accessibilityIdentifier("settingsDoneButton")
                        }
                    }
            }
        }
    }

    private var settingsForm: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { viewModel.isAmphitheaterModeEnabled },
                    set: { enabled in
                        if enabled && (viewModel.hasDeepgramKey || viewModel.hasAnyTurnAIKey) {
                            showAmphitheaterCloudAlert = true
                        } else {
                            viewModel.setAmphitheaterMode(enabled)
                            draftSettings = viewModel.settings
                        }
                    }
                )) {
                    SettingsNavRow(
                        title: "Büyük Amfi Modu (900+ Kişi)",
                        subtitle: viewModel.isAmphitheaterModeEnabled
                            ? "Aktif · Kapatınca önceki ayarların geri gelir"
                            : "Yankılı ve kalabalık salonlar için özel profil",
                        systemImage: "building.columns.fill",
                        color: .indigo
                    )
                }
                .tint(.indigo)
            } header: {
                Text("Hızlı Mod")
            }

            Section {
                NavigationLink {
                    AudioAndAccessibilitySettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Ses, Dil ve Erişilebilirlik",
                        subtitle: audioAccessibilitySummarySubtitle,
                        systemImage: "waveform.and.magnifyingglass",
                        color: .blue
                    )
                }

                NavigationLink {
                    PDFReadingSettingsSubpage(draftSettings: $draftSettings)
                } label: {
                    SettingsNavRow(
                        title: "Okuma Akışı ve Sayfa Takibi",
                        subtitle: readingFlowSummarySubtitle,
                        systemImage: "arrow.up.and.down.text.horizontal",
                        color: .teal
                    )
                }

                NavigationLink {
                    TurnAlertSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Sıra ve İsim Uyarısı",
                        subtitle: turnAlertSummarySubtitle,
                        systemImage: "bell.badge.fill",
                        color: .orange
                    )
                }
            } header: {
                Text("Ses ve Okuma Takibi")
            }

            Section {
                NavigationLink {
                    AppearanceAndThemeSettingsSubpage(draftSettings: $draftSettings)
                } label: {
                    SettingsNavRow(
                        title: "Görünüm, Tema ve Özelleştirme",
                        subtitle: appearanceSummarySubtitle,
                        systemImage: "paintpalette.fill",
                        color: .purple
                    )
                }
            } header: {
                Text("Görünüm ve Kişiselleştirme")
            }

            Section {
                NavigationLink {
                    APIsAndDemoSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Servisler ve API",
                        subtitle: apiSummarySubtitle,
                        systemImage: "key.fill",
                        color: .indigo
                    )
                }

                NavigationLink {
                    BackupSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Veri ve Yedekleme",
                        subtitle: "Verileri dışa ve içe aktar",
                        systemImage: "externaldrive.badge.icloud",
                        color: .green
                    )
                }

                NavigationLink {
                    SettingsGuideSubpage()
                } label: {
                    SettingsNavRow(
                        title: "Kullanım ve Ayarlar Rehberi",
                        subtitle: "Tüm ayarların sade açıklaması",
                        systemImage: "book.pages.fill",
                        color: .mint
                    )
                }
                Toggle("Gelişmiş Tanılama HUD", isOn: $draftSettings.showHiddenDiagnosticsHUD)
                    .accessibilityIdentifier("diagnosticsHUDToggle")
            } header: {
                Text("Sistem ve Veri")
            } footer: {
                HStack {
                    Spacer()
                    Text("t'Lectio \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")")
                        .accessibilityIdentifier("stealthHUDTrigger")
                        .font(.caption2)
                        .foregroundStyle(Color.secondary.opacity(0.45))
                        .padding(.top, 10)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            let now = Date()
                            if now.timeIntervalSince(lastSecretTapTime) > 2.5 {
                                secretTapCount = 1
                            } else {
                                secretTapCount += 1
                            }
                            lastSecretTapTime = now
                            if secretTapCount >= 5 {
                                secretTapCount = 0
                                draftSettings.showHiddenDiagnosticsHUD.toggle()
                                if draftSettings.hapticsEnabled {
                                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                                }
                            }
                        }
                    Spacer()
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Ayarlar")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Bulut Veri Aktarımı Onayı", isPresented: $showAmphitheaterCloudAlert) {
            Button("Onayla ve Aç") {
                viewModel.setAmphitheaterMode(true)
                draftSettings = viewModel.settings
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text(amphitheaterCloudDisclosureMessage)
        }
        .onAppear {
            draftSettings = viewModel.settings
        }
        .onChange(of: draftSettings) { _, updated in
            if updated != viewModel.settings {
                viewModel.updateSettings(updated)
            }
        }
        .onChange(of: viewModel.settings) { _, updated in
            if updated != draftSettings {
                draftSettings = updated
            }
        }
    }

    private var appearanceSummarySubtitle: String {
        "Okuma: \(draftSettings.theme.rawValue) • Kütüphane: \(draftSettings.libraryTheme.rawValue)"
    }

    private var audioAccessibilitySummarySubtitle: String {
        let engine = draftSettings.sttEngine.shortDisplayName
        let tol: String
        switch draftSettings.speechTolerance {
        case .standard: tol = "Standart"
        case .articulatory: tol = "Uyarlanabilir"
        case .maximum: tol = "Maksimum Destek"
        }
        return "\(engine) • \(draftSettings.speechLanguage.displayName) • \(tol)"
    }

    private var readingFlowSummarySubtitle: String {
        if draftSettings.autoScrollPDF {
            return "Otomatik Kaydırma • \(draftSettings.autoScrollBehavior.rawValue)"
        }
        return "Manuel Kaydırma"
    }

    private var turnAlertSummarySubtitle: String {
        let count = draftSettings.parsedTriggerKeywords.count
        return count == 0 ? "Tetik kelime eklenmedi" : "\(count) tetik kelime aktif"
    }

    private var apiSummarySubtitle: String {
        var active: [String] = []
        if draftSettings.sttEngine.isCloudProvider {
            if viewModel.hasAPIKey(for: draftSettings.sttEngine) {
                active.append("\(draftSettings.sttEngine.shortDisplayName) kayıtlı")
            } else {
                active.append("\(draftSettings.sttEngine.shortDisplayName) anahtarı eksik")
            }
        }
        var aiNames: [String] = []
        if viewModel.hasGroqKey { aiNames.append("Groq") }
        if viewModel.hasCloudflareKey { aiNames.append("Cloudflare") }
        if viewModel.hasGeminiKey { aiNames.append("Gemini") }
        if !aiNames.isEmpty {
            active.append(aiNames.joined(separator: "/") + " kayıtlı")
        }
        return active.isEmpty ? "Ses motoru, AI ve simülasyon" : active.joined(separator: " • ")
    }
}

struct SettingsIconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct SettingsRowLabel: View {
    let title: String
    let systemImage: String
    let color: Color

    init(_ title: String, systemImage: String, color: Color) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
    }

    var body: some View {
        HStack(spacing: 11) {
            SettingsIconBadge(systemName: systemImage, color: color)
            Text(title)
                .font(.body)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SettingsNavRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 11) {
            SettingsIconBadge(systemName: systemImage, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 1)
    }
}
