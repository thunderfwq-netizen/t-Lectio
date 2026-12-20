import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

/// Kategorize edilmiş, sade ve görsel önizlemeli iOS Ayarlar ekranı.
struct SettingsSheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    var isEmbedded: Bool = false

    @State private var draftSettings: AppSettings = AppSettings()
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
                Text("Okuma ve Kişiselleştirme")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { viewModel.isAmphitheaterModeEnabled },
                    set: { enabled in
                        viewModel.setAmphitheaterMode(enabled)
                        draftSettings = viewModel.settings
                    }
                )) {
                    SettingsNavRow(
                        title: "Büyük Amfi Modu (900+ Kişi)",
                        subtitle: viewModel.isAmphitheaterModeEnabled
                            ? "Özel mod aktif · Kapatınca önceki ayarların geri gelir"
                            : "Yankılı ve kalabalık salonlar için özel profil",
                        systemImage: "building.columns.fill",
                        color: .indigo
                    )
                }
                .tint(.indigo)
            } header: {
                Text("Özel Mod")
            }

            Section {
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
                    APIsAndDemoSettingsSubpage(draftSettings: $draftSettings)
                        .environment(viewModel)
                } label: {
                    SettingsNavRow(
                        title: "Bağlantılar, Anahtarlar ve Demo",
                        subtitle: apiSummarySubtitle,
                        systemImage: "key.fill",
                        color: .indigo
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
            } header: {
                Text("Yönetim ve Yardım")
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
        .formStyle(.grouped)
        .navigationTitle("Ayarlar")
        .navigationBarTitleDisplayMode(.inline)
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
        if viewModel.hasGeminiKey { active.append("Gemini kayıtlı") }
        return active.isEmpty ? "Anahtar ekle veya demoyu dene" : active.joined(separator: " • ")
    }
}

// MARK: - Kategori 1: Görünüm, Tema ve Özelleştirme
private struct AppearanceAndThemeSettingsSubpage: View {
    @Binding var draftSettings: AppSettings

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SettingsRowLabel("Okuma Teması", systemImage: "doc.richtext.fill", color: .purple)
                        Spacer()
                        Text(draftSettings.theme.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                    }

                    HStack(spacing: 10) {
                        ForEach([ReaderTheme.light, .sepia, .dark], id: \.self) { theme in
                            ReaderThemePreviewCard(
                                theme: theme,
                                highlightColor: draftSettings.highlightColor.swiftUIColor,
                                isSelected: draftSettings.theme == theme
                            ) {
                                withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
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

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SettingsRowLabel("Kütüphane Teması", systemImage: "books.vertical.fill", color: .brown)
                        Spacer()
                        Text(draftSettings.libraryTheme.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                    }

                    HStack(spacing: 10) {
                        ForEach([LibraryThemeMode.light, .sepia, .dark], id: \.self) { mode in
                            LibraryThemePreviewCard(
                                mode: mode,
                                isSelected: draftSettings.libraryTheme == mode
                            ) {
                                withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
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
            } header: {
                Text("Tema Stüdyosu")
            } footer: {
                Text("Okuma ekranı ile kütüphane görünümünü birbirinden bağımsız olarak Açık, Sepya veya Koyu seçebilirsin.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SettingsRowLabel("Vurgu Rengi", systemImage: "highlighter", color: draftSettings.highlightColor.swiftUIColor)
                        Spacer()
                        Text(draftSettings.highlightColor.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 12) {
                        ForEach(HighlightColorOption.allCases) { option in
                            let selected = (draftSettings.highlightColor == option)
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                    draftSettings.highlightColor = option
                                }
                                if draftSettings.hapticsEnabled {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(option.swiftUIColor)
                                        .frame(width: 30, height: 30)
                                        .shadow(color: option.swiftUIColor.opacity(selected ? 0.45 : 0.15), radius: selected ? 5 : 2, y: 1)

                                    if selected {
                                        Circle()
                                            .strokeBorder(Color.primary, lineWidth: 2)
                                            .frame(width: 38, height: 38)
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.black.opacity(0.8))
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 42)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(option.rawValue) vurgu rengi")
                        }
                    }
                }
                .padding(.vertical, 4)

                Toggle(isOn: $draftSettings.keepScreenAwake) {
                    SettingsRowLabel("Ekranı Açık Tut", systemImage: "sun.max.fill", color: .orange)
                }

                Toggle(isOn: $draftSettings.hapticsEnabled) {
                    SettingsRowLabel("Dokunsal Geri Bildirim", systemImage: "iphone.radiowaves.left.and.right", color: .pink)
                }
            } header: {
                Text("Vurgu ve Deneyim")
            }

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
            } header: {
                Text("Ekran Özelleştirmeleri")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Görünüm ve Tema")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Kategori 2: Ses, Dil ve Erişilebilirlik
private struct AudioAndAccessibilitySettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    private var amphitheaterModeBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isAmphitheaterModeEnabled },
            set: { enabled in
                viewModel.setAmphitheaterMode(enabled)
                draftSettings = viewModel.settings
            }
        )
    }

    private var toleranceProfileFooterText: String {
        switch draftSettings.speechTolerance {
        case .standard:
            return "Standart mod hız ve doğruluk için dengelenmiştir: ağır telaffuz modülleri kapalı, tek kelime atlama koruması açıktır."
        case .articulatory:
            return "Uyarlanabilir modda tüm telaffuz modüllerini ve hassasiyet çubuklarını Özelleştirilebilir Tolerans ekranından tek tek ayarlayabilirsin."
        case .maximum:
            return "Yüksek Tolerans modunda tüm koruma modülleri tam güçte otomatik olarak aktiftir."
        }
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: amphitheaterModeBinding) {
                    SettingsNavRow(
                        title: "Büyük Amfi Modu (900+ Kişi)",
                        subtitle: viewModel.isAmphitheaterModeEnabled
                            ? "Aktif · Kapatınca önceki ayarların geri yüklenir"
                            : "Uzak ses, yankı bastırma ve güçlü tetik uyarısı",
                        systemImage: "building.columns.fill",
                        color: .indigo
                    )
                }
                .tint(.indigo)
            } header: {
                Text("Özel Mod")
            } footer: {
                Text("Diğer ayarlarından bağımsız özel bir mod olarak açılıp kapatılabilir. Açıldığında amfi için en yüksek uzak ses, yankı koruması ve 4 darbeli tetik uyarısını devreye alır; kapattığında önceki kişisel ayarlarını otomatik geri yükler.")
                    .fixedSize(horizontal: false, vertical: true)
            }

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

                if draftSettings.sttEngine.isCloudProvider {
                    Label(draftSettings.sttEngine.freeTierBadge, systemImage: "gift.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if draftSettings.sttEngine == .deepgramCloud {
                        Picker(selection: $draftSettings.deepgramModel) {
                            ForEach(DeepgramModelOption.allCases) { model in
                                Text(model.displayName).tag(model)
                            }
                        } label: {
                            SettingsRowLabel("Deepgram Modeli", systemImage: "cloud.fill", color: .cyan)
                        }
                    }

                    if !viewModel.hasAPIKey(for: draftSettings.sttEngine) {
                        NavigationLink {
                            APIsAndDemoSettingsSubpage(draftSettings: $draftSettings)
                        } label: {
                            Label("\(draftSettings.sttEngine.shortDisplayName) anahtarı eksik — dokunup kolayca ekle", systemImage: "key.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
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
                Text("Ses Motoru ve Dil")
            } footer: {
                Text("Uzun derslerde kesintisiz takip için Cihaz İçi Tanıma veya Deepgram önerilir. Sınıf modu uzak sesleri otomatik güçlendirir.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Picker(selection: $draftSettings.speechTolerance) {
                    ForEach(SpeechToleranceProfile.allCases) { profile in
                        Text(profile.displayName).tag(profile)
                    }
                } label: {
                    SettingsRowLabel("Telaffuz Profili", systemImage: "accessibility", color: .purple)
                }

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
                Text("Erişilebilirlik ve Eşleştirme")
            } footer: {
                Text(toleranceProfileFooterText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Ses, Dil ve Erişilebilirlik")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.sttEngine)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.classroomModeEnabled)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: draftSettings.speechTolerance)
    }
}

// MARK: - Kategori 3: PDF Okuma ve Kaydırma
private struct PDFReadingSettingsSubpage: View {
    @Binding var draftSettings: AppSettings

    var body: some View {
        Form {
            Section {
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
                Text("Sayfa Akışı")
            } footer: {
                Text("Otomatik kaydırma aktif kelimeyi kontrol çubuğunun üstünde tutar; manuel kaydırma yaptığında 3 saniye boyunca müdahale etmez.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Okuma Akışı")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.autoScrollPDF)
    }
}

// MARK: - Kategori 4: Sıra Uyarısı
private struct TurnAlertSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var newTriggerKeywordInput: String = ""
    @State private var isNotificationDenied: Bool = false

    var body: some View {
        Form {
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
                        Text("Gemini Akıllı Algılama için Bağlantılar, Anahtarlar ve Demo bölümünden Gemini anahtarı ekleyin.")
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
        .formStyle(.grouped)
        .navigationTitle("Sıra ve İsim Uyarısı")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            UNUserNotificationCenter.current().getNotificationSettings { notifSettings in
                DispatchQueue.main.async {
                    isNotificationDenied = (notifSettings.authorizationStatus == .denied)
                }
            }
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
        .navigationTitle("Küçük Kart")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Kategori 5: API Anahtarları ve Demo
private struct APIsAndDemoSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var apiKeyInput: String = ""
    @State private var azureRegionInput: String = ""
    @State private var keySavedFeedback: String?
    @State private var geminiKeyInput: String = ""
    @State private var geminiSavedFeedback: String?

    private var selectedEngine: STTEngineMode {
        draftSettings.sttEngine
    }

    var body: some View {
        let _ = viewModel.cloudUsageTick

        Form {
            Section {
                Picker(selection: $draftSettings.sttEngine) {
                    ForEach(STTEngineMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                } label: {
                    SettingsRowLabel("Aktif Ses Motoru", systemImage: "waveform", color: .blue)
                }

                if !selectedEngine.isCloudProvider {
                    Label("Seçili Apple motoru cihaz içinde ücretsiz çalışır — API anahtarı gerekmez.", systemImage: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Seçili Ses Motoru")
            } footer: {
                Text("Aşağıda yalnızca şu an seçili olan ses motorunun anahtar girişi ve harcama limiti gösterilir.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            if selectedEngine.isCloudProvider {
                Section {
                    Label(selectedEngine.freeTierBadge, systemImage: "gift.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.blue)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(selectedEngine.apiKeyGuideText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let consoleURL = selectedEngine.apiKeyConsoleURL {
                        Link(destination: consoleURL) {
                            HStack {
                                Label("Resmi Anahtar Sayfasını Aç", systemImage: "arrow.up.right.square.fill")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(selectedEngine.shortDisplayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    SecureField(selectedEngine.apiKeyPlaceholder, text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    if selectedEngine.requiresRegion {
                        HStack {
                            Text("Azure Bölge")
                                .font(.subheadline)
                            Spacer()
                            TextField("westeurope", text: $azureRegionInput)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.subheadline.monospaced())
                                .onSubmit {
                                    viewModel.saveAzureRegion(azureRegionInput)
                                    keySavedFeedback = "Azure bölgesi (\(viewModel.azureRegion)) kaydedildi."
                                }
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                                apiKeyInput = clip
                                keySavedFeedback = "Panodan yapıştırıldı. Kaydet'e dokunabilirsin."
                            } else {
                                keySavedFeedback = "Panoda yapıştırılacak metin bulunamadı."
                            }
                        } label: {
                            Label("Yapıştır", systemImage: "doc.on.clipboard")
                        }
                        .buttonStyle(.borderless)

                        Button("Kaydet") {
                            if selectedEngine.requiresRegion {
                                viewModel.saveAzureRegion(azureRegionInput)
                            }
                            if viewModel.saveAPIKey(apiKeyInput, for: selectedEngine) {
                                apiKeyInput = ""
                                keySavedFeedback = "\(selectedEngine.shortDisplayName) anahtarı iOS Keychain içinde güvenle saklandı."
                            } else {
                                keySavedFeedback = "Anahtar kaydedilemedi. Cihaz kilidini açıp tekrar deneyin."
                            }
                        }
                        .buttonStyle(.borderless)
                        .fontWeight(.semibold)
                        .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Spacer()

                        if viewModel.hasAPIKey(for: selectedEngine) {
                            Button("Sil", role: .destructive) {
                                viewModel.deleteAPIKey(for: selectedEngine)
                                keySavedFeedback = "\(selectedEngine.shortDisplayName) anahtarı silindi."
                            }
                            .buttonStyle(.borderless)
                        }
                    }

                    if viewModel.hasAPIKey(for: selectedEngine) {
                        Label("\(selectedEngine.shortDisplayName) anahtarı kayıtlı", systemImage: "checkmark.shield.fill")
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
                    Text("\(selectedEngine.shortDisplayName) Anahtarı")
                }

                Section {
                    let snap = viewModel.cloudUsageStore.snapshot(for: selectedEngine)
                    let usedMin = viewModel.cloudUsageStore.usedMinutes(for: selectedEngine)
                    let spendUSD = viewModel.cloudUsageStore.estimatedSpendUSD(for: selectedEngine)
                    let remainingMin = viewModel.cloudUsageStore.remainingFreeMinutes(for: selectedEngine)
                    let progress = viewModel.cloudUsageStore.quotaProgress(for: selectedEngine)
                    let overLimit = viewModel.cloudUsageStore.isOverLimit(for: selectedEngine)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Tahmini Kullanım")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(String(format: "%.1f dk · ~$%.2f", usedMin, spendUSD))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(overLimit ? .red : .secondary)
                        }

                        ProgressView(value: progress)
                            .tint(overLimit ? .red : .accentColor)

                        HStack {
                            if snap.spendingLimitUSD > 0 {
                                Text(String(format: "Özel limit: $%.0f", snap.spendingLimitUSD))
                            } else {
                                Text(String(format: "Ücretsiz kota kalan: ~%.0f dk", remainingMin))
                            }
                            Spacer()
                            Text(String(format: "Tarife: ~$%.2f/saat", selectedEngine.estimatedHourlyCostUSD))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    if overLimit {
                        Label("Belirlenen kota veya harcama sınırına ulaşıldı. Ücretsiz Apple motoruna geçebilir veya sağlayıcı panelini kontrol edebilirsin.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Stepper(
                        value: Binding(
                            get: { snap.spendingLimitUSD },
                            set: { viewModel.setSpendingLimitUSD($0, for: selectedEngine) }
                        ),
                        in: 0...300,
                        step: 5
                    ) {
                        HStack {
                            Text("Harcama Uyarı Limiti")
                            Spacer()
                            Text(snap.spendingLimitUSD == 0 ? "Ücretsiz Kota" : String(format: "$%.0f", snap.spendingLimitUSD))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    if selectedEngine.supportsLiveQuotaCheck && viewModel.hasAPIKey(for: selectedEngine) {
                        Button {
                            viewModel.refreshLiveQuota(for: selectedEngine)
                        } label: {
                            HStack {
                                Label(
                                    viewModel.isFetchingLiveQuota ? "Canlı Kredi Sorgulanıyor..." : "Canlı Krediyi Sorgula",
                                    systemImage: "arrow.clockwise.circle.fill"
                                )
                                Spacer()
                                if viewModel.isFetchingLiveQuota {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(viewModel.isFetchingLiveQuota)

                        if let live = viewModel.liveQuotaInfo {
                            Label(live.summary, systemImage: "gauge.with.dots.needle.67percent")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.green)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let err = viewModel.liveQuotaError {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    HStack {
                        if let billingURL = selectedEngine.billingDashboardURL {
                            Link(destination: billingURL) {
                                Label("Fatura / Kota Paneli", systemImage: "creditcard.fill")
                                    .font(.subheadline)
                            }
                        }
                        Spacer()
                        Button("Sayacı Sıfırla", role: .destructive) {
                            viewModel.resetCloudUsage(for: selectedEngine)
                        }
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                    }
                } header: {
                    Text("\(selectedEngine.shortDisplayName) Harcama Limiti ve Kota")
                } footer: {
                    Text("Dinleme süren canlı ölçülerek tahmini maliyet hesaplanır. Kesin fatura bakiyesi için sağlayıcının Fatura Paneli bağlantısını kullanabilirsin.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section {
                if let geminiURL = URL(string: "https://aistudio.google.com/apikey") {
                    Link(destination: geminiURL) {
                        Label("Google AI Studio Anahtar Sayfasını Aç", systemImage: "arrow.up.right.square.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                }

                SecureField("Gemini API Anahtarı", text: $geminiKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack(spacing: 12) {
                    Button {
                        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                            geminiKeyInput = clip
                            geminiSavedFeedback = "Panodan yapıştırıldı. Kaydet'e dokunabilirsin."
                        } else {
                            geminiSavedFeedback = "Panoda yapıştırılacak metin bulunamadı."
                        }
                    } label: {
                        Label("Yapıştır", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.borderless)

                    Button("Kaydet") {
                        if viewModel.saveGeminiKey(geminiKeyInput) {
                            geminiKeyInput = ""
                            geminiSavedFeedback = "Gemini anahtarı Keychain'de güvenle saklandı."
                        } else {
                            geminiSavedFeedback = "Gemini anahtarı kaydedilemedi."
                        }
                    }
                    .buttonStyle(.borderless)
                    .fontWeight(.semibold)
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
                Text("Yapay Zekâ Kelime Anlamı")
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

                Toggle("Kelime Atlama Testi", isOn: $draftSettings.simulatorSkipWords)
            } header: {
                Text("Demo Modu")
            } footer: {
                Text("Mikrofon olmadan akışı denemek içindir; gerçek ses kaydı yapmaz.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Bağlantılar ve Demo")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            azureRegionInput = viewModel.azureRegion
        }
        .onChange(of: draftSettings.sttEngine) { _, _ in
            apiKeyInput = ""
            keySavedFeedback = nil
            viewModel.liveQuotaInfo = nil
            viewModel.liveQuotaError = nil
        }
    }
}

// MARK: - Alt Sayfa 3b: Özelleştirilebilir Tolerans Ayarları
private struct CustomToleranceSettingsSubpage: View {
    @Binding var tuning: SpeechToleranceTuning

    private var strictnessLabel: String {
        if tuning.strictnessLevel < 0.74 {
            return "Esnek"
        } else if tuning.strictnessLevel <= 0.84 {
            return "Dengeli"
        } else {
            return "Sıkı"
        }
    }

    private var offTextLabel: String {
        if tuning.offTextDelaySeconds <= 3.0 {
            return "Hızlı"
        } else if tuning.offTextDelaySeconds <= 5.5 {
            return "Dengeli"
        } else {
            return "Sabırlı"
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 8) {
                    presetButton(title: "Sıkı", preset: .strict)
                    presetButton(title: "Dengeli", preset: .balanced)
                    presetButton(title: "Maksimum", preset: .maximumSupport)
                    presetButton(
                        title: "Amfi",
                        preset: SpeechToleranceTuning(
                            letterConfusionEnabled: true,
                            mispronunciationEnabled: true,
                            wordSkipResilienceEnabled: true,
                            maxSkippedWords: 4,
                            strictnessLevel: 0.70,
                            offTextDelaySeconds: 6.0
                        )
                    )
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
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Eşleşme Eşiği")
                        Spacer()
                        Text("%\(Int((tuning.strictnessLevel * 100).rounded())) · \(strictnessLabel)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $tuning.strictnessLevel, in: 0.65...0.92, step: 0.01)
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("PDF Dışı Konuşma Gecikmesi")
                        Spacer()
                        Text(String(format: "%.1f sn · %@", tuning.offTextDelaySeconds, offTextLabel))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $tuning.offTextDelaySeconds, in: 2.0...8.0, step: 0.5)
                }
                .padding(.vertical, 2)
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
                    SettingsRowLabel("Tüm Verileri Yedekle", systemImage: "square.and.arrow.up", color: .blue)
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
                Text("Ayarların, okuma geçmişin, kelime defterin ve öğrenme istatistiklerin tek bir JSON dosyasına kaydedilir.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Veri ve Yedekleme")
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
// MARK: - Stüdyo Kalitesinde Görsel Tema Önizleme Kartları
private struct ReaderThemePreviewCard: View {
    let theme: ReaderTheme
    let highlightColor: Color
    let isSelected: Bool
    let action: () -> Void

    private var canvasColor: Color {
        switch theme {
        case .light: return Color(red: 0.99, green: 0.99, blue: 1.0)
        case .sepia: return Color(red: 0.96, green: 0.92, blue: 0.84)
        case .dark: return Color(red: 0.10, green: 0.11, blue: 0.14)
        }
    }

    private var headerBarColor: Color {
        switch theme {
        case .light: return Color(red: 0.94, green: 0.95, blue: 0.97)
        case .sepia: return Color(red: 0.91, green: 0.86, blue: 0.77)
        case .dark: return Color(red: 0.15, green: 0.17, blue: 0.21)
        }
    }

    private var inkColor: Color {
        switch theme {
        case .light: return Color(red: 0.16, green: 0.18, blue: 0.23)
        case .sepia: return Color(red: 0.30, green: 0.23, blue: 0.15)
        case .dark: return Color(red: 0.90, green: 0.92, blue: 0.96)
        }
    }

    private var subtitleTag: String {
        switch theme {
        case .light: return "Gündüz"
        case .sepia: return "Kağıt"
        case .dark: return "Gece"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                // Mini okuyucu ekranı önizlemesi
                VStack(alignment: .leading, spacing: 0) {
                    // Üst mini araç çubuğu
                    HStack(spacing: 3) {
                        Circle().fill(inkColor.opacity(0.28)).frame(width: 3.5, height: 3.5)
                        Spacer()
                        Capsule().fill(inkColor.opacity(0.22)).frame(width: 24, height: 4)
                        Spacer()
                        Circle().fill(inkColor.opacity(0.28)).frame(width: 3.5, height: 3.5)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(headerBarColor)

                    // Mini metin bloğu + canlı vurgulu kelime
                    VStack(alignment: .leading, spacing: 5) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(inkColor.opacity(0.72))
                            .frame(width: 38, height: 4.5)

                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(inkColor.opacity(0.26))
                            .frame(maxWidth: .infinity)
                            .frame(height: 3.2)

                        HStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(inkColor.opacity(0.26))
                                .frame(width: 14, height: 3.2)

                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(highlightColor.opacity(0.85))
                                .frame(width: 28, height: 6.5)

                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(inkColor.opacity(0.26))
                                .frame(maxWidth: .infinity)
                                .frame(height: 3.2)
                        }

                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(inkColor.opacity(0.22))
                            .frame(width: 52, height: 3.2)

                        Spacer(minLength: 4)

                        // Mini alt ilerleme çubuğu
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(inkColor.opacity(0.14))
                                Capsule().fill(highlightColor).frame(width: geo.size.width * 0.55)
                            }
                        }
                        .frame(height: 3)
                    }
                    .padding(8)
                }
                .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
                .background(canvasColor)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            isSelected ? Color.accentColor : Color.primary.opacity(0.13),
                            lineWidth: isSelected ? 2.2 : 0.8
                        )
                )
                .shadow(color: Color.black.opacity(isSelected ? 0.14 : 0.05), radius: isSelected ? 7 : 3, y: 2)
                .scaleEffect(isSelected ? 1.02 : 1.0)

                VStack(spacing: 1) {
                    HStack(spacing: 4) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color.accentColor)
                        }
                        Text(theme.rawValue)
                            .font(.caption.weight(isSelected ? .bold : .semibold))
                            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    }
                    Text(subtitleTag)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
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
        case .light: return Color(red: 0.95, green: 0.96, blue: 0.98)
        case .sepia: return Color(red: 0.94, green: 0.90, blue: 0.82)
        case .dark: return Color(red: 0.09, green: 0.10, blue: 0.13)
        }
    }

    private var cardColor: Color {
        switch mode {
        case .light: return Color.white
        case .sepia: return Color(red: 0.98, green: 0.95, blue: 0.89)
        case .dark: return Color(red: 0.16, green: 0.18, blue: 0.22)
        }
    }

    private var inkColor: Color {
        switch mode {
        case .light: return Color(red: 0.20, green: 0.22, blue: 0.27)
        case .sepia: return Color(red: 0.32, green: 0.24, blue: 0.16)
        case .dark: return Color(red: 0.88, green: 0.90, blue: 0.95)
        }
    }

    private var subtitleTag: String {
        switch mode {
        case .light: return "Ferah"
        case .sepia: return "Sıcak"
        case .dark: return "Koyu"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                // Mini kütüphane rafı önizlemesi
                VStack(alignment: .leading, spacing: 6) {
                    // Mini arama çubuğu
                    HStack(spacing: 4) {
                        Circle().fill(inkColor.opacity(0.25)).frame(width: 4, height: 4)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(inkColor.opacity(0.18))
                            .frame(width: 30, height: 3)
                        Spacer()
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(cardColor)
                    )

                    // 2'li kitap kartları + ilerleme çizgileri
                    HStack(spacing: 6) {
                        miniBookTile(accent: .blue, progress: 0.72)
                        miniBookTile(accent: .orange, progress: 0.38)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, minHeight: 82, alignment: .topLeading)
                .background(surfaceColor)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            isSelected ? Color.accentColor : Color.primary.opacity(0.13),
                            lineWidth: isSelected ? 2.2 : 0.8
                        )
                )
                .shadow(color: Color.black.opacity(isSelected ? 0.14 : 0.05), radius: isSelected ? 7 : 3, y: 2)
                .scaleEffect(isSelected ? 1.02 : 1.0)

                VStack(spacing: 1) {
                    HStack(spacing: 4) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color.accentColor)
                        }
                        Text(mode.rawValue)
                            .font(.caption.weight(isSelected ? .bold : .semibold))
                            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    }
                    Text(subtitleTag)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func miniBookTile(accent: Color, progress: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3.5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accent.opacity(0.78))
                .frame(maxWidth: .infinity)
                .frame(height: 11)
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(inkColor.opacity(0.32))
                .frame(maxWidth: .infinity)
                .frame(height: 2.5)
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(inkColor.opacity(0.20))
                .frame(width: 18, height: 2.5)
            Spacer(minLength: 2)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(inkColor.opacity(0.14))
                    Capsule().fill(accent).frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 2.5)
        }
        .padding(5)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(cardColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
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
            title: "Görünüm, Tema ve Özelleştirme",
            icon: "paintpalette.fill",
            color: .purple,
            items: [
                GuideItem(name: "Okuma ve Kütüphane Teması", summary: "Okuma ekranının ve belge listesinin Açık, Sepya veya Koyu görünümünü birbirinden bağımsız seçebilirsin."),
                GuideItem(name: "Vurgu Rengi", summary: "Okunan kelimenin üzerinde görünen fosforlu işaretin rengini belirler."),
                GuideItem(name: "Ekranı Açık Tut ve Dokunsal Geri Bildirim", summary: "Dinleme sırasında ekranın kapanmasını engeller ve önemli adımlarda hafif titreşim verir."),
                GuideItem(name: "Odak Modu ve Küçük Kart", summary: "Sade metin akışının yazı tipini, boyutunu ve diğer uygulamalarda yüzen küçük kartın görünümünü özelleştirir.")
            ]
        ),
        GuideGroup(
            title: "Ses, Dil ve Erişilebilirlik",
            icon: "waveform.and.magnifyingglass",
            color: .blue,
            items: [
                GuideItem(name: "Ses Motoru ve Okuma Dili", summary: "Konuşmayı yazıya çeviren motoru ve belgenin dilini seçersin. Doğru dil seçimi kelime yakalama hızını artırır."),
                GuideItem(name: "Cihaz İçi Tanıma ve Sınıf Modu", summary: "Apple motorunu internet olmadan çalıştırmanı ve uzaktaki konuşmacıyı daha net duymanı sağlar."),
                GuideItem(name: "Telaffuz Profili ve Tolerans", summary: "Takibin ne kadar sıkı veya esnek olacağını belirler. Uyarlanabilir seçilirse eşleşme eşiğini ve gecikmeyi ince ayarlayabilirsin."),
                GuideItem(name: "Gürültü Bastırma, Yeniden Kilitlen ve İleri Bakış", summary: "Arka plan seslerini azaltır, takip koparsa doğru yeri otomatik bulur ve kaç kelime ilerisinin taranacağını belirler.")
            ]
        ),
        GuideGroup(
            title: "Okuma Akışı ve Sayfa Takibi",
            icon: "arrow.up.and.down.text.horizontal",
            color: .teal,
            items: [
                GuideItem(name: "Otomatik Kaydırma", summary: "Okuma ilerledikçe sayfayı kendiliğinden aşağı kaydırır. Elle kaydırırsan 3 saniye boyunca seni bölmez."),
                GuideItem(name: "Kaydırma Modu ve Akıcılığı", summary: "Sayfanın satır satır mı yoksa yumuşak mı kayacağını ve kaydırma hızını ayarlar."),
                GuideItem(name: "Yakınlaştırma", summary: "Okunan satırı daha rahat görmen için PDF'yi otomatik yakınlaştırır.")
            ]
        ),
        GuideGroup(
            title: "Sıra ve İsim Uyarısı",
            icon: "bell.badge.fill",
            color: .orange,
            items: [
                GuideItem(name: "Tetik Kelimeler", summary: "Adını veya takip etmek istediğin kelimeleri eklersin. Duyulduğunda telefon titreşir ve bildirim verir."),
                GuideItem(name: "Gemini Akıllı Algılama", summary: "Ses motoru adını biraz eksik veya farklı duysa bile bağlamdan anlayıp seni uyarmaya yardımcı olur."),
                GuideItem(name: "Uyarı ve Titreşimi Test Et", summary: "Gerçek dersten önce bildirim ve titreşimin sorunsuz çalıştığını kontrol etmeni sağlar.")
            ]
        ),
        GuideGroup(
            title: "Veri ve Yedekleme",
            icon: "externaldrive.badge.icloud",
            color: .green,
            items: [
                GuideItem(name: "Yedekle ve Geri Yükle", summary: "Tüm ayarlarını, okuma geçmişini ve kelime defterini tek bir dosya olarak kaydedip başka bir zaman geri yükleyebilirsin.")
            ]
        ),
        GuideGroup(
            title: "Bağlantılar, Anahtarlar ve Demo",
            icon: "key.fill",
            color: .indigo,
            items: [
                GuideItem(name: "Servis Anahtarları ve Kelime Anlamı", summary: "Deepgram ve Gemini anahtarlarını güvenle saklamanı, kelimelerin bağlamsal anlamını otomatik almanı sağlar."),
                GuideItem(name: "Demo Modu", summary: "Mikrofon kullanmadan okuma akışını ve kelime atlama davranışını denemeni sağlar.")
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
        .navigationTitle("Kullanım Rehberi")
        .navigationBarTitleDisplayMode(.inline)
    }
}
