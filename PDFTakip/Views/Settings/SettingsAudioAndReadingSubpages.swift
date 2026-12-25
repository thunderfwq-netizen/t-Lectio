import SwiftUI
import UIKit
import UserNotifications

// MARK: - Kategori 2: Ses, Dil ve Erişilebilirlik
struct AudioAndAccessibilitySettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings
    @State private var pendingCloudEngine: STTEngineMode?
    @State private var showAmphitheaterCloudAlert: Bool = false

    private var amphitheaterModeBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isAmphitheaterModeEnabled },
            set: { enabled in
                if enabled && (viewModel.hasDeepgramKey || viewModel.hasAnyTurnAIKey) {
                    showAmphitheaterCloudAlert = true
                } else {
                    viewModel.setAmphitheaterMode(enabled)
                    draftSettings = viewModel.settings
                }
            }
        )
    }

    private var sttEngineBinding: Binding<STTEngineMode> {
        Binding(
            get: { draftSettings.sttEngine },
            set: { newEngine in
                if newEngine.isCloudProvider && newEngine != draftSettings.sttEngine {
                    pendingCloudEngine = newEngine
                } else {
                    draftSettings.sttEngine = newEngine
                }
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
                Picker(selection: sttEngineBinding) {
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
                        SettingsRowLabel("Cihaz İçini Tercih Et", systemImage: "iphone.radiowaves.left.and.right", color: .indigo)
                    }
                    Toggle("Yalnızca Cihaz İçi STT", isOn: $draftSettings.requireOnDeviceRecognition)
                    Text("Açıksa Apple Bulut STT'ye geçilmez ve eksik SpeechAnalyzer modeli otomatik indirilmez. Diğer isteğe bağlı AI servisleri ayrı yönetilir.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
        .alert(
            "Bulut Ses Aktarımı Onayı",
            isPresented: Binding(
                get: { pendingCloudEngine != nil },
                set: { if !$0 { pendingCloudEngine = nil } }
            )
        ) {
            Button("Onayla ve Seç") {
                if let chosen = pendingCloudEngine {
                    draftSettings.sttEngine = chosen
                }
                pendingCloudEngine = nil
            }
            Button("Vazgeç", role: .cancel) {
                pendingCloudEngine = nil
            }
        } message: {
            if let chosen = pendingCloudEngine {
                Text("Seçtiğiniz \(chosen.shortDisplayName) motoru, canlı mikrofon sesinizi kendi API anahtarınızla \(chosen.shortDisplayName) sunucularına gönderir. Devam etmek istiyor musunuz?")
            }
        }
        .alert("Bulut Veri Aktarımı Onayı", isPresented: $showAmphitheaterCloudAlert) {
            Button("Onayla ve Aç") {
                viewModel.setAmphitheaterMode(true)
                draftSettings = viewModel.settings
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Büyük Amfi Modu açıldığında kayıtlı API anahtarınız bulunduğu için canlı ses/metin akışı bulut sağlayıcınıza (Deepgram / Yapay Zekâ) yönlendirilecektir. Onaylıyor musunuz?")
        }
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.sttEngine)
        .animation(.easeInOut(duration: 0.22), value: draftSettings.classroomModeEnabled)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: draftSettings.speechTolerance)
    }
}

// MARK: - Kategori 3: PDF Okuma ve Kaydırma
struct PDFReadingSettingsSubpage: View {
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
struct TurnAlertSettingsSubpage: View {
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
                        SettingsRowLabel("Yapay Zekâ Akıllı Algılama", systemImage: "sparkles", color: .blue)
                    }
                    .disabled(!viewModel.hasAnyTurnAIKey)

                    if !viewModel.hasAnyTurnAIKey {
                        Text("Akıllı algılama için Servisler ve API bölümünden Groq, Cloudflare veya Gemini anahtarı ekleyin.")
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

// MARK: - Alt Sayfa 3b: Özelleştirilebilir Tolerans Ayarları
struct CustomToleranceSettingsSubpage: View {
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
