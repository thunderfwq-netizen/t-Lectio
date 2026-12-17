import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

/// Apple iOS Ayarlar estetiğinde, kademeli gösterim (Progressive Disclosure) ilkeli ayarlar ekranı.
struct SettingsSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    @State private var draftSettings: AppSettings = AppSettings()
    @State private var newTriggerKeywordInput: String = ""
    @State private var isNotificationDenied: Bool = false
    @State private var secretTapCount: Int = 0
    @State private var lastSecretTapTime: Date = .distantPast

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
            audioLanguageSection
            pdfReadingSection
            turnAlertSection
            appearanceSection
            advancedLinksSection
        }
        .formStyle(.grouped)
        .navigationTitle("Ayarlar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            draftSettings = viewModel.settings
            UNUserNotificationCenter.current().getNotificationSettings { notifSettings in
                DispatchQueue.main.async {
                    isNotificationDenied = (notifSettings.authorizationStatus == .denied)
                }
            }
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
        .animation(.easeInOut(duration: 0.22), value: draftSettings.sttEngine)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.classroomModeEnabled)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.autoScrollPDF)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.parsedTriggerKeywords.isEmpty)
    }

    @ViewBuilder
    private var audioLanguageSection: some View {
            Section {
                Picker(selection: $draftSettings.sttEngine) {
                    ForEach(STTEngineMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                } label: {
                    SettingsRowLabel("Ses Motoru", systemImage: "waveform", color: .blue)
                }

                Picker(selection: $draftSettings.speechLanguage) {
                    ForEach(SpeechLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                } label: {
                    SettingsRowLabel("Okuma Dili", systemImage: "globe", color: .teal)
                }

                if draftSettings.sttEngine == .appleSpeech || draftSettings.sttEngine == .appleAnalyzer {
                    Toggle(isOn: $draftSettings.preferOnDeviceRecognition) {
                        SettingsRowLabel("Cihaz İçi Tanıma", systemImage: "iphone.radiowaves.left.and.right", color: .indigo)
                    }
                }

                if draftSettings.sttEngine == .deepgramCloud {
                    Picker(selection: $draftSettings.deepgramModel) {
                        ForEach(DeepgramModelOption.allCases) { model in
                            Text(model.displayName).tag(model)
                        }
                    } label: {
                        SettingsRowLabel("Deepgram Modeli", systemImage: "cloud.fill", color: .cyan)
                    }

                    if !viewModel.hasDeepgramKey {
                        Label("Deepgram API anahtarı eksik — Gelişmiş Ayarlar'dan ekleyin.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Toggle(isOn: $draftSettings.classroomModeEnabled) {
                    SettingsRowLabel("Sınıf / Uzak Ses", systemImage: "mic.badge.plus", color: .green)
                }

                if draftSettings.classroomModeEnabled {
                    Picker(selection: $draftSettings.classroomSensitivity) {
                        ForEach(ClassroomSensitivityProfile.allCases) { profile in
                            Text(profile.displayName).tag(profile)
                        }
                    } label: {
                        SettingsRowLabel("Uzak Ses Profili", systemImage: "dial.medium", color: .mint)
                    }
                }
            } header: {
                Text("Ses ve Dil")
            } footer: {
                Text("Uzun derslerde kesintisiz takip için Cihaz İçi Tanıma veya Deepgram önerilir. Sınıf modu uzak sesleri otomatik güçlendirir.")
                    .fixedSize(horizontal: false, vertical: true)
            }
    }

    @ViewBuilder
    private var pdfReadingSection: some View {
            Section {
                Picker(selection: $draftSettings.highlightColor) {
                    ForEach(HighlightColorOption.allCases) { option in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(option.swiftUIColor)
                                .frame(width: 12, height: 12)
                            Text(option.rawValue)
                        }
                        .tag(option)
                    }
                } label: {
                    SettingsRowLabel("Vurgu Rengi", systemImage: "highlighter", color: draftSettings.highlightColor.swiftUIColor)
                }

                Toggle(isOn: $draftSettings.autoScrollPDF) {
                    SettingsRowLabel("Otomatik Kaydırma", systemImage: "arrow.up.and.down.text.horizontal", color: .blue)
                }

                if draftSettings.autoScrollPDF {
                    Picker(selection: $draftSettings.autoScrollBehavior) {
                        ForEach(AutoScrollBehavior.allCases) { behavior in
                            Text(behavior.rawValue).tag(behavior)
                        }
                    } label: {
                        SettingsRowLabel("Kaydırma Modu", systemImage: "text.alignleft", color: .teal)
                    }

                    Picker(selection: $draftSettings.autoZoomBehavior) {
                        ForEach(AutoZoomBehavior.allCases) { zoomMode in
                            Text(zoomMode.rawValue).tag(zoomMode)
                        }
                    } label: {
                        SettingsRowLabel("Yakınlaştırma", systemImage: "magnifyingglass", color: .indigo)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SettingsRowLabel("Kaydırma Akıcılığı", systemImage: "hare.fill", color: .orange)
                        Picker("Kaydırma Akıcılığı", selection: $draftSettings.autoScrollSmoothness) {
                            ForEach(AutoScrollSmoothness.allCases) { smoothness in
                                Text(smoothness.rawValue).tag(smoothness)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("PDF Okuma ve Kaydırma")
            } footer: {
                Text("Otomatik kaydırma aktif kelimeyi kontrol çubuğunun üstünde tutar; manuel kaydırma yaptığında 3 saniye boyunca müdahale etmez.")
                    .fixedSize(horizontal: false, vertical: true)
            }
    }

    @ViewBuilder
    private var turnAlertSection: some View {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SettingsRowLabel("Tetik Kelimeler", systemImage: "bell.badge.fill", color: .orange)
                        Spacer()
                        let kwCount = draftSettings.parsedTriggerKeywords.count
                        if kwCount > 0 {
                            Text("\(kwCount) aktif")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.orange.opacity(0.16), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("Adın veya tetik kelime (örn: Ahmet)", text: $newTriggerKeywordInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { addPendingTriggerKeyword() }

                        Button("Ekle") {
                            addPendingTriggerKeyword()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(newTriggerKeywordInput.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                    }

                    if !draftSettings.parsedTriggerKeywords.isEmpty {
                        WordFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                            ForEach(draftSettings.parsedTriggerKeywords, id: \.self) { kw in
                                HStack(spacing: 5) {
                                    Text(kw)
                                        .font(.caption.weight(.semibold))
                                    Button {
                                        draftSettings.removeTriggerKeyword(kw)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.orange.opacity(0.16), in: Capsule())
                                .foregroundStyle(.primary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    if isNotificationDenied {
                        HStack(spacing: 8) {
                            Image(systemName: "bell.slash.fill")
                                .foregroundStyle(.orange)
                            Text("iOS bildirim izni kapalı; arka planda uyarı görünmez.")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Button("İzin Ver") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.vertical, 4)

                if !draftSettings.parsedTriggerKeywords.isEmpty {
                    Toggle(isOn: $draftSettings.geminiTriggerAssistEnabled) {
                        SettingsRowLabel("Gemini Akıllı Algılama", systemImage: "sparkles", color: .blue)
                    }
                    .disabled(!viewModel.hasGeminiKey)

                    if !viewModel.hasGeminiKey {
                        Text("Gemini Akıllı Algılama için Gelişmiş Ayarlar'dan Gemini API anahtarı ekleyin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    viewModel.testTriggerAlert()
                } label: {
                    SettingsRowLabel("Uyarı ve Titreşimi Test Et", systemImage: "bell.and.waves.left.and.right.fill", color: .orange)
                        .foregroundStyle(.primary)
                }
            } header: {
                Text("Sıra Uyarısı")
            } footer: {
                Text("Eklediğin isim veya kelimeler duyulduğunda titreşim ve bildirimle uyarır; arka plandayken küçük kartı kapatıp tek dokunuşla dönmeni sağlar.")
                    .fixedSize(horizontal: false, vertical: true)
            }
    }

    @ViewBuilder
    private var appearanceSection: some View {
            Section {
                Picker(selection: $draftSettings.theme) {
                    ForEach(ReaderTheme.allCases) { theme in
                        Text(theme.rawValue).tag(theme)
                    }
                } label: {
                    SettingsRowLabel("Okuma Teması", systemImage: "paintpalette.fill", color: .purple)
                }

                Picker(selection: $draftSettings.libraryTheme) {
                    ForEach(LibraryThemeMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                } label: {
                    SettingsRowLabel("Kütüphane Teması", systemImage: "books.vertical.fill", color: .brown)
                }

                Toggle(isOn: $draftSettings.keepScreenAwake) {
                    SettingsRowLabel("Ekranı Açık Tut", systemImage: "sun.max.fill", color: .orange)
                }

                Toggle(isOn: $draftSettings.hapticsEnabled) {
                    SettingsRowLabel("Dokunsal Geri Bildirim", systemImage: "iphone.radiowaves.left.and.right", color: .pink)
                }
            } header: {
                Text("Görünüm ve Deneyim")
            }
    }

    @ViewBuilder
    private var advancedLinksSection: some View {
            Section {
                NavigationLink {
                    FocusTypographySettingsSubpage(draftSettings: $draftSettings)
                } label: {
                    SettingsNavRow(
                        title: "Odak Modu ve Tipografi",
                        subtitle: "\(draftSettings.focusFontDesign.rawValue) • \(Int(draftSettings.focusFontSize)) pt",
                        systemImage: "textformat.size",
                        color: .indigo
                    )
                }

                NavigationLink {
                    PiPAppearanceSettingsSubpage(draftSettings: $draftSettings)
                } label: {
                    SettingsNavRow(
                        title: "Küçük Kart (PiP)",
                        subtitle: "\(draftSettings.pipTheme.rawValue) • \(draftSettings.pipLayoutMode.rawValue)",
                        systemImage: "pip.fill",
                        color: .blue
                    )
                }

                NavigationLink {
                    AdvancedSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Gelişmiş Ses, API ve Demo",
                        subtitle: advancedSummarySubtitle,
                        systemImage: "slider.horizontal.3",
                        color: .gray
                    )
                }

                NavigationLink {
                    BackupSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Yedekleme ve Veri",
                        subtitle: "JSON dışa ve içe aktar",
                        systemImage: "externaldrive.badge.icloud",
                        color: .green
                    )
                }
            } header: {
                Text("Özelleştirme ve Gelişmiş")
            } footer: {
                HStack {
                    Spacer()
                    Text("t'Lectio 1.0")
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

    private var advancedSummarySubtitle: String {
        switch draftSettings.speechTolerance {
        case .standard:
            return "Standart"
        case .articulatory:
            return "Uyarlanabilir • \(draftSettings.customTolerance.activeModuleCount)/3 modül"
        case .maximum:
            return "Yüksek Tolerans • Tam Koruma"
        }
    }

    private func addPendingTriggerKeyword() {
        let trimmed = newTriggerKeywordInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return }
        draftSettings.addTriggerKeywords(trimmed)
        newTriggerKeywordInput = ""
        viewModel.requestNotificationPermissionIfNeeded()
    }
}

// MARK: - Apple Ayarlar Tarzı Tutarlı İkon & Satır Bileşenleri
private struct SettingsIconBadge: View {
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

private struct SettingsRowLabel: View {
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

private struct SettingsNavRow: View {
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

// MARK: - Alt Sayfa 1: Odak Modu ve Tipografi
private struct FocusTypographySettingsSubpage: View {
    @Binding var draftSettings: AppSettings

    var body: some View {
        Form {
            Section("Yazı Tipi ve Ölçek") {
                Picker(selection: $draftSettings.focusFontDesign) {
                    ForEach(FocusFontDesign.allCases) { design in
                        Text(design.rawValue).tag(design)
                    }
                } label: {
                    SettingsRowLabel("Yazı Tipi", systemImage: "textformat", color: .indigo)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Yazı Boyutu")
                        Spacer()
                        Text("\(Int(draftSettings.focusFontSize)) pt")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.focusFontSize, in: 16...36, step: 1)
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Satır Aralığı")
                        Spacer()
                        Text("\(Int(draftSettings.focusLineSpacing)) pt")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.focusLineSpacing, in: 6...22, step: 2)
                }
                .padding(.vertical, 2)
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Vurgu Stili")
                        .font(.subheadline)
                    Picker("Vurgu Stili", selection: $draftSettings.highlightStyle) {
                        ForEach(HighlightStyleOption.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 2)

                Toggle(isOn: $draftSettings.dimPastWords) {
                    SettingsRowLabel("Okunan Kelimeleri Soluklaştır", systemImage: "eye.slash", color: .gray)
                }
            } header: {
                Text("Odak Vurgusu")
            } footer: {
                Text("Bu ayarlar yalnızca Odak görünümünü etkiler; orijinal PDF sayfa düzenini değiştirmez.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Odak ve Tipografi")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Alt Sayfa 2: Küçük Kart (PiP)
private struct PiPAppearanceSettingsSubpage: View {
    @Binding var draftSettings: AppSettings

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Kart Teması")
                        .font(.subheadline)
                    Picker("Kart Teması", selection: $draftSettings.pipTheme) {
                        ForEach(PiPCardTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Kart Düzeni")
                        .font(.subheadline)
                    Picker("Kart Düzeni", selection: $draftSettings.pipLayoutMode) {
                        ForEach(PiPLayoutMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 2)
            } header: {
                Text("Küçük Kart Görünümü")
            } footer: {
                Text("Diğer uygulamalarda gezinirken ekranda yüzen küçük okuma kartının görünümünü belirler.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Küçük Kart (PiP)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Alt Sayfa 3: Gelişmiş Ayarlar (Ses İşleme, API Anahtarları, Demo)
private struct AdvancedSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var apiKeyInput: String = ""
    @State private var keySavedFeedback: String?
    @State private var geminiKeyInput: String = ""
    @State private var geminiSavedFeedback: String?

    private var toleranceProfileFooterText: String {
        switch draftSettings.speechTolerance {
        case .standard:
            return "Standart mod hız ve doğruluk için dengelenmiştir: ağır telaffuz modülleri kapalı, tek kelime STT atlama koruması açıktır (%80 eşik)."
        case .articulatory:
            return "Uyarlanabilir modda tüm tolerans modüllerini ve hassasiyet eşiklerini Özelleştirilebilir Tolerans ekranından tek tek ayarlayabilirsin."
        case .maximum:
            return "Yüksek Tolerans modunda tüm 5 koruma modülü tam güçte (4 kelime atlama, esnek eşik) otomatik olarak aktiftir."
        }
    }

    var body: some View {
        Form {
            Section {
                Picker(selection: $draftSettings.speechTolerance) {
                    ForEach(SpeechToleranceProfile.allCases) { profile in
                        Text(profile.displayName).tag(profile)
                    }
                } label: {
                    SettingsRowLabel("Telaffuz Profili", systemImage: "waveform.and.magnifyingglass", color: .blue)
                }

                if draftSettings.speechTolerance == .articulatory {
                    NavigationLink {
                        CustomToleranceSettingsSubpage(draftSettings: $draftSettings)
                    } label: {
                        SettingsNavRow(
                            title: "Özelleştirilebilir Tolerans",
                            subtitle: "\(draftSettings.customTolerance.activeModuleCount)/3 modül • %\(Int(round(draftSettings.customTolerance.strictnessLevel * 100)))",
                            systemImage: "slider.vertical.3",
                            color: .orange
                        )
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Toggle(isOn: $draftSettings.enableHardwareNoiseSuppression) {
                    SettingsRowLabel("Donanımsal Gürültü Bastırma", systemImage: "ear.and.waveform", color: .teal)
                }

                Toggle(isOn: $draftSettings.wideResyncEnabled) {
                    SettingsRowLabel("Otomatik Yeniden Kilitlen", systemImage: "scope", color: .indigo)
                }

                Stepper(value: $draftSettings.lookaheadWindowSize, in: 6...14) {
                    HStack {
                        Text("İleri Bakış Penceresi")
                        Spacer()
                        Text("\(draftSettings.lookaheadWindowSize) kelime")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Button {
                    viewModel.testSelectedSTTEngine()
                } label: {
                    HStack {
                        SettingsRowLabel("Ses Motorunu Test Et", systemImage: "mic.badge.plus", color: .green)
                            .foregroundStyle(.primary)
                        if viewModel.isTestingSTT {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isTestingSTT)

                if let testResult = viewModel.sttTestResult {
                    Text(testResult)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Ses İşleme ve Eşleştirme")
            } footer: {
                Text(toleranceProfileFooterText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                SecureField("Deepgram API Anahtarı", text: $apiKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {
                    Button("Keychain'e Kaydet") {
                        if viewModel.saveDeepgramKey(apiKeyInput) {
                            apiKeyInput = ""
                            keySavedFeedback = "API anahtarı iOS Keychain içinde güvenle saklandı."
                        } else {
                            keySavedFeedback = "Anahtar kaydedilemedi. Cihaz kilidini açıp tekrar deneyin."
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()

                    if viewModel.hasDeepgramKey {
                        Button("Sil", role: .destructive) {
                            viewModel.deleteDeepgramKey()
                            keySavedFeedback = "Deepgram anahtarı silindi."
                        }
                        .buttonStyle(.borderless)
                    }
                }

                if viewModel.hasDeepgramKey {
                    Label("Deepgram anahtarı kayıtlı", systemImage: "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                if let feedback = keySavedFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Deepgram Pro (Keychain)")
            }

            Section {
                SecureField("Gemini API Anahtarı", text: $geminiKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {
                    Button("Keychain'e Kaydet") {
                        if viewModel.saveGeminiKey(geminiKeyInput) {
                            geminiKeyInput = ""
                            geminiSavedFeedback = "Gemini anahtarı Keychain'de güvenle saklandı."
                        } else {
                            geminiSavedFeedback = "Gemini anahtarı kaydedilemedi."
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()

                    if viewModel.hasGeminiKey {
                        Button("Sil", role: .destructive) {
                            viewModel.deleteGeminiKey()
                            geminiSavedFeedback = "Gemini anahtarı silindi."
                        }
                        .buttonStyle(.borderless)
                    }
                }

                if viewModel.hasGeminiKey {
                    Label("Gemini API anahtarı kayıtlı", systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                if let feedback = geminiSavedFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Toggle(isOn: $draftSettings.autoFetchAIMeaning) {
                    SettingsRowLabel("Kelimeye Basınca AI Açıklasın", systemImage: "text.bubble.fill", color: .blue)
                }
                .disabled(!viewModel.hasGeminiKey)
            } header: {
                Text("Yapay Zekâ Kelime Anlamı (Gemini)")
            } footer: {
                Text("Etkinleştirildiğinde seçtiğin kelime ve cümle bağlamı Google Gemini API'ye gönderilir.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Demo Okuma Hızı")
                        Spacer()
                        Text("\(Int(draftSettings.simulatorWPM)) WPM")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.simulatorWPM, in: 80...300, step: 10)
                }
                .padding(.vertical, 2)

                Toggle("Kelime Atlama Testi (9'da 1)", isOn: $draftSettings.simulatorSkipWords)
            } header: {
                Text("Demo Modu (Simülasyon)")
            } footer: {
                Text("Mikrofon olmadan akışı denemek içindir; gerçek ses kaydı yapmaz.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Gelişmiş Ayarlar")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: draftSettings.speechTolerance)
    }
}

// MARK: - Alt Sayfa 4: Yedekleme ve Veri Güvenliği
private struct BackupSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var showBackupImporter: Bool = false
    @State private var cachedBackupDoc: BackupExportDocument = BackupExportDocument(data: Data())

    var body: some View {
        Form {
            Section {
                ShareLink(
                    item: cachedBackupDoc,
                    preview: SharePreview("tLectio_Yedek.json")
                ) {
                    SettingsRowLabel("Tüm Verileri Yedekle (JSON)", systemImage: "square.and.arrow.up", color: .blue)
                        .foregroundStyle(.primary)
                }

                Button {
                    showBackupImporter = true
                } label: {
                    SettingsRowLabel("Yedekten Geri Yükle (JSON)", systemImage: "square.and.arrow.down", color: .green)
                        .foregroundStyle(.primary)
                }
            } header: {
                Text("JSON Yedekleme")
            } footer: {
                Text("Ayarların, okuma geçmişin, kelime defterin ve öğrenme istatistiklerin tek bir JSON dosyasına kaydedilir.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Yedekleme")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            cachedBackupDoc = viewModel.exportBackupDocument()
        }
        .fileImporter(
            isPresented: $showBackupImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                viewModel.importBackup(from: url)
                draftSettings = viewModel.settings
                cachedBackupDoc = viewModel.exportBackupDocument()
            }
        }
    }
}

// MARK: - Alt Sayfa 3.5: Özelleştirilebilir Tolerans (Tek Kumanda Paneli)
private struct CustomToleranceSettingsSubpage: View {
    @Binding var draftSettings: AppSettings

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $draftSettings.customTolerance.letterConfusionEnabled) {
                    SettingsRowLabel("Harf Karıştırma (b-d, p-b)", systemImage: "character.book.closed.fill", color: .indigo)
                }

                Toggle(isOn: $draftSettings.customTolerance.mispronunciationEnabled) {
                    SettingsRowLabel("Yanlış Telaffuz ve Peltek", systemImage: "waveform.badge.magnifyingglass", color: .blue)
                }

                Toggle(isOn: $draftSettings.customTolerance.wordSkipResilienceEnabled) {
                    SettingsRowLabel("Kelime Atlama Koruması", systemImage: "forward.end.fill", color: .orange)
                }

                if draftSettings.customTolerance.wordSkipResilienceEnabled {
                    Stepper(value: $draftSettings.customTolerance.maxSkippedWords, in: 1...4) {
                        HStack {
                            Text("Maks. Atlanan Kelime")
                            Spacer()
                            Text("\(draftSettings.customTolerance.maxSkippedWords) kelime")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }

            } header: {
                Text("Akıllı Koruma Modülleri")
            } footer: {
                Text("Yalnızca ihtiyacın olan modülleri açık bırakarak motoru kendi okuma tarzına göre birebir ayarlayabilirsin.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Eşleşme Hassasiyeti")
                        Spacer()
                        Text("%\(Int(round(draftSettings.customTolerance.strictnessLevel * 100)))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.customTolerance.strictnessLevel, in: 0.65...0.92, step: 0.02)
                    HStack {
                        Text("Daha Esnek")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Daha Katı")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("PDF Dışı Konuşma Eşiği")
                        Spacer()
                        Text(String(format: "%.1f sn", draftSettings.customTolerance.offTextDelaySeconds))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.customTolerance.offTextDelaySeconds, in: 2.0...8.0, step: 0.5)
                }
                .padding(.vertical, 2)
            } header: {
                Text("İnce Ayarlar")
            } footer: {
                Text("Düşük hassasiyet zor telaffuzlarda daha rahat ilerler; yüksek hassasiyet yanlış sıçramalara karşı daha katı davranır.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Özelleştirilebilir Tolerans")
        .navigationBarTitleDisplayMode(.inline)

    }

}
