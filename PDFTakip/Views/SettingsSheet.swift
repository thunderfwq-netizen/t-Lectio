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
                SettingsOptionPickerRow(
                    title: "Ses Motoru",
                    systemImage: "waveform",
                    color: .blue,
                    selection: $draftSettings.sttEngine,
                    options: STTEngineMode.allCases,
                    optionTitle: { $0.rawValue }
                )

                SettingsOptionPickerRow(
                    title: "Okuma Dili",
                    systemImage: "globe",
                    color: .teal,
                    selection: $draftSettings.speechLanguage,
                    options: SpeechLanguage.allCases,
                    optionTitle: { $0.displayName }
                )

                if draftSettings.sttEngine == .appleSpeech || draftSettings.sttEngine == .appleAnalyzer {
                    Toggle(isOn: $draftSettings.preferOnDeviceRecognition) {
                        SettingsRowLabel("Cihaz İçi Tanıma", systemImage: "iphone.radiowaves.left.and.right", color: .indigo)
                    }
                }

                if draftSettings.sttEngine == .deepgramCloud {
                    SettingsOptionPickerRow(
                        title: "Bulut Ses Modeli",
                        systemImage: "cloud.fill",
                        color: .cyan,
                        selection: $draftSettings.deepgramModel,
                        options: DeepgramModelOption.allCases,
                        optionTitle: { $0.displayName }
                    )

                    if !viewModel.hasDeepgramKey {
                        Label("Bulut ses anahtarı eksik — Gelişmiş Ayarlar'dan ekleyin.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Toggle(isOn: $draftSettings.classroomModeEnabled) {
                    SettingsRowLabel("Sınıf / Uzak Ses", systemImage: "mic.badge.plus", color: .green)
                }

                if draftSettings.classroomModeEnabled {
                    SettingsOptionPickerRow(
                        title: "Uzak Ses Profili",
                        systemImage: "dial.medium",
                        color: .mint,
                        selection: $draftSettings.classroomSensitivity,
                        options: ClassroomSensitivityProfile.allCases,
                        optionTitle: { $0.displayName }
                    )
                }
            } header: {
                Text("Ses ve Dil")
            } footer: {
                Text("Uzun derslerde kesintisiz takip için Cihaz İçi Tanıma veya bulut ses motoru önerilir. Sınıf modu uzak sesleri otomatik güçlendirir.")
                    .fixedSize(horizontal: false, vertical: true)
            }
    }

    @ViewBuilder
    private var pdfReadingSection: some View {
            Section {
                SettingsOptionPickerRow(
                    title: "Vurgu Rengi",
                    systemImage: "highlighter",
                    color: draftSettings.highlightColor.swiftUIColor,
                    selection: $draftSettings.highlightColor,
                    options: HighlightColorOption.allCases,
                    optionTitle: { $0.rawValue },
                    optionSwatch: { $0.swiftUIColor }
                )

                Toggle(isOn: $draftSettings.autoScrollPDF) {
                    SettingsRowLabel("Otomatik Kaydırma", systemImage: "arrow.up.and.down.text.horizontal", color: .blue)
                }

                if draftSettings.autoScrollPDF {
                    SettingsOptionPickerRow(
                        title: "Kaydırma Modu",
                        systemImage: "text.alignleft",
                        color: .teal,
                        selection: $draftSettings.autoScrollBehavior,
                        options: AutoScrollBehavior.allCases,
                        optionTitle: { $0.rawValue }
                    )

                    SettingsOptionPickerRow(
                        title: "Yakınlaştırma",
                        systemImage: "magnifyingglass",
                        color: .indigo,
                        selection: $draftSettings.autoZoomBehavior,
                        options: AutoZoomBehavior.allCases,
                        optionTitle: { $0.rawValue }
                    )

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
                        SettingsRowLabel("Akıllı Bağlam Algılama", systemImage: "sparkles", color: .blue)
                    }
                    .disabled(!viewModel.hasGeminiKey)

                    if !viewModel.hasGeminiKey {
                        Text("Akıllı Bağlam Algılama için Gelişmiş Ayarlar bölümünden yapay zekâ anahtarı ekleyin.")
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
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SettingsRowLabel("Okuma Teması", systemImage: "paintpalette.fill", color: .purple)
                        Spacer()
                        Text(draftSettings.theme.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                    }

                    HStack(spacing: 10) {
                        ForEach([ReaderTheme.light, .sepia, .dark], id: \.self) { theme in
                            ReaderThemePreviewCard(
                                theme: theme,
                                highlightColor: draftSettings.highlightColor.swiftUIColor,
                                isSelected: draftSettings.theme == theme
                            ) {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    draftSettings.theme = theme
                                }
                                if draftSettings.hapticsEnabled {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 6)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SettingsRowLabel("Kütüphane Teması", systemImage: "books.vertical.fill", color: .brown)
                        Spacer()
                        Text(draftSettings.libraryTheme.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                    }

                    HStack(spacing: 10) {
                        ForEach([LibraryThemeMode.light, .sepia, .dark], id: \.self) { mode in
                            LibraryThemePreviewCard(
                                mode: mode,
                                isSelected: draftSettings.libraryTheme == mode
                            ) {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    draftSettings.libraryTheme = mode
                                }
                                if draftSettings.hapticsEnabled {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 6)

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
                        title: "Küçük Kart",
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
                        subtitle: "Verileri dışa ve içe aktar",
                        systemImage: "externaldrive.badge.icloud",
                        color: .green
                    )
                }

                NavigationLink {
                    SettingsGuideSubpage()
                } label: {
                    SettingsNavRow(
                        title: "Ayarlar Rehberi",
                        subtitle: "Tüm ayarların sade açıklaması",
                        systemImage: "book.pages.fill",
                        color: .teal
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
            return "Peltek & Harf Yutma"
        case .maximum:
            return "Maksimum Destek"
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
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
                SettingsOptionPickerRow(
                    title: "Yazı Tipi",
                    systemImage: "textformat",
                    color: .indigo,
                    selection: $draftSettings.focusFontDesign,
                    options: FocusFontDesign.allCases,
                    optionTitle: { $0.rawValue }
                )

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
        .navigationTitle("Küçük Kart")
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
                SettingsOptionPickerRow(
                    title: "Telaffuz Profili",
                    systemImage: "waveform.and.magnifyingglass",
                    color: .blue,
                    selection: $draftSettings.speechTolerance,
                    options: SpeechToleranceProfile.allCases,
                    optionTitle: { $0.displayName }
                )

                if draftSettings.speechTolerance == .articulatory {
                    NavigationLink {
                        CustomToleranceSettingsSubpage(tuning: $draftSettings.customTolerance)
                    } label: {
                        HStack {
                            SettingsRowLabel("Özelleştirilebilir Tolerans", systemImage: "slider.horizontal.3", color: .purple)
                            Spacer()
                            Text("\(draftSettings.customTolerance.activeModuleCount)/3 aktif")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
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
                    Button("Güvenle Kaydet") {
                        if viewModel.saveDeepgramKey(apiKeyInput) {
                            apiKeyInput = ""
                            keySavedFeedback = "Anahtar cihazda şifreli olarak güvenle saklandı."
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
                Text("Bulut Ses Anahtarı")
            }

            Section {
                SecureField("Gemini API Anahtarı", text: $geminiKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {
                    Button("Güvenle Kaydet") {
                        if viewModel.saveGeminiKey(geminiKeyInput) {
                            geminiKeyInput = ""
                            geminiSavedFeedback = "Yapay zekâ anahtarı cihazda şifreli olarak saklandı."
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
                    SettingsRowLabel("Kelimeye Basınca Anlamı Otomatik Aç", systemImage: "text.bubble.fill", color: .blue)
                }
                .disabled(!viewModel.hasGeminiKey)
            } header: {
                Text("Bağlamsal Açıklama Anahtarı")
            } footer: {
                Text("Etkinleştirildiğinde seçtiğin kelime ve cümle bağlamı açıklama üretmek için bulut servise gönderilir.")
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

                Toggle("Kelime Atlama Testi", isOn: $draftSettings.simulatorSkipWords)
            } header: {
                Text("Demo Modu")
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

// MARK: - Alt Sayfa 3b: Özelleştirilebilir Tolerans Ayarları
private struct CustomToleranceSettingsSubpage: View {
    @Binding var tuning: SpeechToleranceTuning

    private var strictnessZone: (label: String, detail: String, tint: Color) {
        if tuning.strictnessLevel < 0.74 {
            return ("Esnek", "Eksik veya farklı duyulan kelimeleri daha kolay yakalar.", .teal)
        } else if tuning.strictnessLevel <= 0.84 {
            return ("Dengeli", "Hız ve doğruluk arasında günlük okuma için ideal denge.", .blue)
        } else {
            return ("Sıkı", "Yalnızca çok net eşleşmelerde ilerler, yanlış sıçramaları azaltır.", .indigo)
        }
    }

    private var offTextZone: (label: String, detail: String, tint: Color) {
        if tuning.offTextDelaySeconds <= 3.0 {
            return ("Hızlı", "Metin dışı sohbet başladığında kısa sürede duraklatır.", .orange)
        } else if tuning.offTextDelaySeconds <= 5.5 {
            return ("Dengeli", "Kısa açıklamalarda takibi kesmeden sabırlı bekler.", .blue)
        } else {
            return ("Sabırlı", "Uzun yan açıklamalardan sonra bile kaldığın yerden devam eder.", .teal)
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 8) {
                    presetButton(title: "Sıkı", preset: .strict)
                    presetButton(title: "Dengeli", preset: .balanced)
                    presetButton(title: "Maksimum", preset: .maximumSupport)
                }
                .padding(.vertical, 2)
            } header: {
                Text("Hızlı Ön Ayarlar")
            } footer: {
                Text("Ağır telaffuz modüllerini kapatmak eşleştirmeyi hızlandırır; açmak zorlu telaffuzlarda takibi yumuşatır.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Toggle(isOn: $tuning.letterConfusionEnabled) {
                    SettingsRowLabel("Harf Karışıklığı & Peltek Desteği", systemImage: "textformat.abc", color: .indigo)
                }

                Toggle(isOn: $tuning.mispronunciationEnabled) {
                    SettingsRowLabel("Fonetik Telaffuz Toleransı", systemImage: "waveform", color: .blue)
                }

                Toggle(isOn: $tuning.wordSkipResilienceEnabled) {
                    SettingsRowLabel("Kelime Atlama Koruması", systemImage: "forward.frame", color: .teal)
                }

                if tuning.wordSkipResilienceEnabled {
                    Stepper(value: $tuning.maxSkippedWords, in: 1...4) {
                        HStack {
                            Text("Maksimum Atlanan Kelime")
                            Spacer()
                            Text("\(tuning.maxSkippedWords) kelime")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Tolerans Modülleri")
            }

            Section {
                SoftIndustrialSliderControl(
                    title: "Eşleşme Eşiği",
                    systemImage: "dial.medium.fill",
                    valueText: "%\(Int((tuning.strictnessLevel * 100).rounded()))",
                    zoneLabel: strictnessZone.label,
                    zoneDetail: strictnessZone.detail,
                    tint: strictnessZone.tint,
                    leftCaption: "Esnek",
                    centerCaption: "Dengeli",
                    rightCaption: "Sıkı",
                    value: $tuning.strictnessLevel,
                    range: 0.65...0.92,
                    step: 0.01,
                    tickCount: 7
                )
                .padding(.vertical, 6)

                SoftIndustrialSliderControl(
                    title: "PDF Dışı Konuşma Gecikmesi",
                    systemImage: "timer",
                    valueText: String(format: "%.1f sn", tuning.offTextDelaySeconds),
                    zoneLabel: offTextZone.label,
                    zoneDetail: offTextZone.detail,
                    tint: offTextZone.tint,
                    leftCaption: "2.0 sn · Hızlı",
                    centerCaption: "5.0 sn",
                    rightCaption: "8.0 sn · Sabırlı",
                    value: $tuning.offTextDelaySeconds,
                    range: 2.0...8.0,
                    step: 0.5,
                    tickCount: 7
                )
                .padding(.vertical, 6)
            } header: {
                Text("Hassasiyet ve Zamanlama")
            } footer: {
                Text("Eşik arttıkça yanlış sıçramalar azalır; düştükçe eksik veya farklı algılanan kelimeler daha kolay yakalanır.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Özelleştirilebilir Tolerans")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func presetButton(title: String, preset: SpeechToleranceTuning) -> some View {
        let isSelected = (tuning == preset)
        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                tuning = preset
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor.opacity(0.4) : Color.primary.opacity(0.08), lineWidth: 0.75)
                        )
                )
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

/// Soft-endüstriyel hassas kaydırma çubuğu (değer rozeti, bölge etiketi, ölçek çentikleri ve dokunsal adım).
private struct SoftIndustrialSliderControl: View {
    let title: String
    let systemImage: String
    let valueText: String
    let zoneLabel: String
    let zoneDetail: String
    let tint: Color
    let leftCaption: String
    let centerCaption: String
    let rightCaption: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let tickCount: Int

    @State private var isDragging: Bool = false

    private var progress: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tint.opacity(0.12))
                    )

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer(minLength: 6)

                Text(zoneLabel)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(tint.opacity(0.12)))

                Text(valueText)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                            )
                    )
            }

            GeometryReader { geo in
                let trackHeight: CGFloat = 10
                let thumbSize: CGFloat = 24
                let usableWidth = max(1, geo.size.width - thumbSize)
                let thumbX = CGFloat(progress) * usableWidth

                ZStack(alignment: .leading) {
                    // Gömülü alt ray
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: trackHeight)
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
                        )

                    // Ölçek çentikleri
                    HStack {
                        ForEach(0..<max(2, tickCount), id: \.self) { index in
                            Circle()
                                .fill(Color.primary.opacity(0.16))
                                .frame(width: 2.5, height: 2.5)
                            if index < max(2, tickCount) - 1 {
                                Spacer()
                            }
                        }
                    }
                    .padding(.horizontal, thumbSize / 2)

                    // Aktif dolgu çubuğu
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.68), tint],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(trackHeight, thumbX + thumbSize / 2), height: trackHeight)

                    // Tutma diski
                    Circle()
                        .fill(Color(.systemBackground))
                        .frame(width: thumbSize, height: thumbSize)
                        .overlay(
                            Circle()
                                .strokeBorder(tint, lineWidth: isDragging ? 2.5 : 2)
                        )
                        .overlay(
                            Circle()
                                .fill(tint)
                                .frame(width: 6, height: 6)
                        )
                        .shadow(color: Color.black.opacity(0.14), radius: isDragging ? 5 : 3, y: 1.5)
                        .scaleEffect(isDragging ? 1.08 : 1.0)
                        .offset(x: thumbX)
                }
                .frame(height: 32)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            if !isDragging { isDragging = true }
                            let fraction = min(max((gesture.location.x - thumbSize / 2) / usableWidth, 0), 1)
                            let rawVal = range.lowerBound + Double(fraction) * (range.upperBound - range.lowerBound)
                            let stepped = (rawVal / step).rounded() * step
                            let clamped = min(max(stepped, range.lowerBound), range.upperBound)
                            if abs(clamped - value) >= step * 0.45 {
                                value = clamped
                                UISelectionFeedbackGenerator().selectionChanged()
                            }
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                                isDragging = false
                            }
                        }
                )
            }
            .frame(height: 32)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue("\(valueText), \(zoneLabel)")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    value = min(range.upperBound, ((value + step) / step).rounded() * step)
                case .decrement:
                    value = max(range.lowerBound, ((value - step) / step).rounded() * step)
                @unknown default:
                    break
                }
            }

            HStack {
                Text(leftCaption)
                Spacer()
                Text(centerCaption)
                Spacer()
                Text(rightCaption)
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(.secondary)

            Text(zoneDetail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
                    SettingsRowLabel("Yedeği Dışa Aktar", systemImage: "square.and.arrow.up", color: .blue)
                        .foregroundStyle(.primary)
                }

                Button {
                    showBackupImporter = true
                } label: {
                    SettingsRowLabel("Yedekten Geri Yükle", systemImage: "square.and.arrow.down", color: .green)
                        .foregroundStyle(.primary)
                }
            } header: {
                Text("Yedekleme")
            } footer: {
                Text("Ayarların, okuma geçmişin, kelime defterin ve okuma istatistiklerin tek bir yedek dosyasına kaydedilir.")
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
// MARK: - Görsel Tema Önizleme Kartları
private struct ReaderThemePreviewCard: View {
    let theme: ReaderTheme
    let highlightColor: Color
    let isSelected: Bool
    let action: () -> Void

    private var surfaceColor: Color {
        switch theme {
        case .light: return Color(red: 0.99, green: 0.99, blue: 1.0)
        case .sepia: return Color(red: 0.96, green: 0.92, blue: 0.85)
        case .dark: return Color(red: 0.11, green: 0.12, blue: 0.15)
        }
    }

    private var inkColor: Color {
        switch theme {
        case .light: return Color(red: 0.18, green: 0.20, blue: 0.24)
        case .sepia: return Color(red: 0.32, green: 0.25, blue: 0.17)
        case .dark: return Color(red: 0.88, green: 0.90, blue: 0.94)
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                // Mini sayfa önizlemesi
                VStack(alignment: .leading, spacing: 5) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(inkColor.opacity(0.65))
                        .frame(width: 34, height: 4)

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(inkColor.opacity(0.28))
                        .frame(maxWidth: .infinity)
                        .frame(height: 3.5)

                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(inkColor.opacity(0.28))
                            .frame(width: 18, height: 3.5)

                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(highlightColor.opacity(0.75))
                            .frame(width: 24, height: 5.5)

                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(inkColor.opacity(0.28))
                            .frame(maxWidth: .infinity)
                            .frame(height: 3.5)
                    }

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(inkColor.opacity(0.24))
                        .frame(width: 48, height: 3.5)
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(surfaceColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(
                                    isSelected ? Color.accentColor : Color.primary.opacity(0.12),
                                    lineWidth: isSelected ? 2 : 0.75
                                )
                        )
                )
                .shadow(color: Color.black.opacity(isSelected ? 0.10 : 0.04), radius: isSelected ? 5 : 2, y: 1.5)

                HStack(spacing: 4) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    Text(theme.rawValue)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct LibraryThemePreviewCard: View {
    let mode: LibraryThemeMode
    let isSelected: Bool
    let action: () -> Void

    private var surfaceColor: Color {
        switch mode {
        case .light: return Color(red: 0.96, green: 0.97, blue: 0.98)
        case .sepia: return Color(red: 0.95, green: 0.91, blue: 0.84)
        case .dark: return Color(red: 0.10, green: 0.11, blue: 0.14)
        }
    }

    private var cardColor: Color {
        switch mode {
        case .light: return Color.white
        case .sepia: return Color(red: 0.99, green: 0.96, blue: 0.91)
        case .dark: return Color(red: 0.17, green: 0.19, blue: 0.23)
        }
    }

    private var inkColor: Color {
        switch mode {
        case .light: return Color(red: 0.22, green: 0.24, blue: 0.28)
        case .sepia: return Color(red: 0.34, green: 0.26, blue: 0.18)
        case .dark: return Color(red: 0.85, green: 0.88, blue: 0.93)
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                // Mini kütüphane kart ızgarası önizlemesi
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(inkColor.opacity(0.35))
                        .frame(width: 28, height: 3.5)

                    HStack(spacing: 6) {
                        miniBookTile(accent: .blue)
                        miniBookTile(accent: .orange)
                    }
                }
                .padding(9)
                .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(surfaceColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(
                                    isSelected ? Color.accentColor : Color.primary.opacity(0.12),
                                    lineWidth: isSelected ? 2 : 0.75
                                )
                        )
                )
                .shadow(color: Color.black.opacity(isSelected ? 0.10 : 0.04), radius: isSelected ? 5 : 2, y: 1.5)

                HStack(spacing: 4) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    Text(mode.rawValue)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func miniBookTile(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent.opacity(0.65))
                .frame(width: 14, height: 3)
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(inkColor.opacity(0.30))
                .frame(maxWidth: .infinity)
                .frame(height: 2.5)
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(inkColor.opacity(0.20))
                .frame(width: 18, height: 2.5)
        }
        .padding(5)
        .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(cardColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(inkColor.opacity(0.10), lineWidth: 0.5)
                )
        )
    }
}

// MARK: - Alt Sayfa 5: Ayarlar Rehberi
private struct SettingsGuideSubpage: View {
    private struct GuideItem: Identifiable {
        let id = UUID()
        let name: String
        let summary: String
    }

    private struct GuideGroup: Identifiable {
        let id = UUID()
        let title: String
        let icon: String
        let color: Color
        let items: [GuideItem]
    }

    private let groups: [GuideGroup] = [
        GuideGroup(
            title: "Ses ve Dil",
            icon: "waveform",
            color: .blue,
            items: [
                GuideItem(name: "Ses Motoru", summary: "Konuşmayı yazıya çeviren motoru seçersin. Apple yerleşik çalışır, Deepgram bulut üzerinden daha yüksek doğruluk sunar."),
                GuideItem(name: "Okuma Dili", summary: "Okunan PDF'nin dilini belirler. Doğru dili seçmek kelime yakalama hızını artırır."),
                GuideItem(name: "Cihaz İçi Tanıma", summary: "Apple motorunu internet olmadan, doğrudan telefon içinde çalıştırır."),
                GuideItem(name: "Sınıf / Uzak Ses", summary: "Konuşmacı uzaktaysa mikrofon hassasiyetini yükselterek sesi daha net duymayı sağlar.")
            ]
        ),
        GuideGroup(
            title: "PDF Okuma ve Kaydırma",
            icon: "arrow.up.and.down.text.horizontal",
            color: .teal,
            items: [
                GuideItem(name: "Vurgu Rengi", summary: "Okunan kelimenin üzerinde görünen fosforlu işaretin rengini değiştirir."),
                GuideItem(name: "Otomatik Kaydırma", summary: "Okuma ilerledikçe sayfayı kendiliğinden aşağı kaydırır. Elle kaydırırsan 3 saniye boyunca seni bölmez."),
                GuideItem(name: "Kaydırma Modu ve Akıcılığı", summary: "Sayfanın satır satır mı yoksa yumuşak mı kayacağını ve kaydırma hızını ayarlar."),
                GuideItem(name: "Yakınlaştırma", summary: "Okunan satırı daha rahat görmen için PDF'yi otomatik yakınlaştırır.")
            ]
        ),
        GuideGroup(
            title: "Sıra Uyarısı",
            icon: "bell.badge.fill",
            color: .orange,
            items: [
                GuideItem(name: "Tetik Kelimeler", summary: "Adını veya takip etmek istediğin kelimeleri eklersin. Duyulduğunda telefon titreşir ve bildirim verir."),
                GuideItem(name: "Gemini Akıllı Algılama", summary: "Ses motoru adını biraz eksik veya farklı duysa bile bağlamdan anlayıp seni uyarmaya yardımcı olur."),
                GuideItem(name: "Uyarı ve Titreşimi Test Et", summary: "Gerçek dersten önce bildirim ve titreşimin sorunsuz çalıştığını kontrol etmeni sağlar.")
            ]
        ),
        GuideGroup(
            title: "Görünüm ve Deneyim",
            icon: "paintpalette.fill",
            color: .purple,
            items: [
                GuideItem(name: "Okuma ve Kütüphane Teması", summary: "Okuma ekranının ve belge listesinin Açık, Sepya veya Koyu renk görünümünü belirler."),
                GuideItem(name: "Ekranı Açık Tut", summary: "Dinleme sırasında ekranın kendiliğinden kapanmasını engeller."),
                GuideItem(name: "Dokunsal Geri Bildirim", summary: "Önemli işlemlerde hafif titreşim hissi verir.")
            ]
        ),
        GuideGroup(
            title: "Odak Modu ve Küçük Kart",
            icon: "textformat.size",
            color: .indigo,
            items: [
                GuideItem(name: "Odak Modu ve Tipografi", summary: "PDF'yi sade metin akışı olarak okurken yazı tipini, boyutunu ve satır aralığını ayarlamanı sağlar."),
                GuideItem(name: "Küçük Kart", summary: "Başka bir uygulamadayken ekranda yüzen mini takip penceresinin temasını ve düzenini seçersin.")
            ]
        ),
        GuideGroup(
            title: "Gelişmiş Ayarlar ve Tolerans",
            icon: "slider.horizontal.3",
            color: .gray,
            items: [
                GuideItem(name: "Telaffuz Profili", summary: "Takibin ne kadar sıkı veya esnek olacağını belirler. Uyarlanabilir seçilirse her ayarı tek tek düzenleyebilirsin."),
                GuideItem(name: "Eşleşme Eşiği", summary: "Bir kelimenin kabul edilmesi için gereken benzerlik oranıdır. Yükseldikçe yanlış atlama azalır, düştükçe zor duyulan kelimeler daha kolay yakalanır."),
                GuideItem(name: "PDF Dışı Konuşma Gecikmesi", summary: "Konuşmacı metin dışı bir açıklama yaptığında uygulamanın kaç saniye sonra beklemeye geçeceğini belirler."),
                GuideItem(name: "Gürültü Bastırma ve Yeniden Kilitlen", summary: "Arka plan seslerini azaltır ve okuma kaybolursa metinde doğru yeri kendiliğinden yeniden bulur."),
                GuideItem(name: "İleri Bakış Penceresi", summary: "Uygulamanın aktif kelimeden sonra kaç kelime ilerisini aynı anda tarayacağını belirler."),
                GuideItem(name: "API Anahtarları ve Demo Modu", summary: "Deepgram ve Gemini anahtarlarını güvenle saklamanı, ayrıca mikrofon olmadan akışı denemeni sağlar.")
            ]
        ),
        GuideGroup(
            title: "Yedekleme ve Veri",
            icon: "externaldrive.badge.icloud",
            color: .green,
            items: [
                GuideItem(name: "Yedekle ve Geri Yükle", summary: "Tüm ayarlarını, okuma geçmişini ve kelime defterini tek bir dosya olarak kaydedip başka bir zaman geri yükleyebilirsin.")
            ]
        )
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.teal)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hangi Ayar Ne İşe Yarar?")
                            .font(.subheadline.weight(.semibold))
                        Text("Uygulamadaki tüm ayarların kısa ve sade özetini aşağıda bulabilirsin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                        )
                )

                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: group.icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 25, height: 25)
                                .background(group.color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                            Text(group.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(group.items.enumerated()), id: \.element.id) { idx, item in
                                if idx > 0 {
                                    Divider()
                                        .opacity(0.45)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(item.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                            .overlay(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                            )
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Ayarlar Rehberi")
        .navigationBarTitleDisplayMode(.inline)
    }
}
// MARK: - Kesilmesiz Alt Sayfa Seçici Satırı (WCAG / Dynamic Type uyumlu)
private struct SettingsOptionPickerRow<Option: Hashable & Identifiable>: View {
    let title: String
    let systemImage: String
    let color: Color
    @Binding var selection: Option
    let options: [Option]
    let optionTitle: (Option) -> String
    var optionSwatch: ((Option) -> Color)? = nil

    var body: some View {
        NavigationLink {
            SettingsOptionSelectionList(
                title: title,
                selection: $selection,
                options: options,
                optionTitle: optionTitle,
                optionSwatch: optionSwatch
            )
        } label: {
            HStack(spacing: 11) {
                SettingsIconBadge(systemName: systemImage, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if let swatch = optionSwatch?(selection) {
                            Circle()
                                .fill(swatch)
                                .frame(width: 9, height: 9)
                        }
                        Text(optionTitle(selection))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), seçili: \(optionTitle(selection))")
    }
}

private struct SettingsOptionSelectionList<Option: Hashable & Identifiable>: View {
    let title: String
    @Binding var selection: Option
    let options: [Option]
    let optionTitle: (Option) -> String
    var optionSwatch: ((Option) -> Color)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(options) { option in
                Button {
                    selection = option
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        if let swatch = optionSwatch?(option) {
                            Circle()
                                .fill(swatch)
                                .frame(width: 14, height: 14)
                        }
                        Text(optionTitle(option))
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if option == selection {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
