import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Kategori 5: Servisler ve API
struct APIsAndDemoSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var apiKeyInput: String = ""
    @State private var azureRegionInput: String = ""
    @State private var keySavedFeedback: String?
    @State private var geminiKeyInput: String = ""
    @State private var geminiSavedFeedback: String?
    @State private var groqKeyInput: String = ""
    @State private var groqSavedFeedback: String?
    @State private var cfAccountIDInput: String = ""
    @State private var cfTokenInput: String = ""
    @State private var cfSavedFeedback: String?
    @State private var showTurnAIProviders: Bool = false
    @State private var showQuotaDetails: Bool = false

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
                    SettingsRowLabel("Ses Motoru", systemImage: "waveform", color: .blue)
                }
            } header: {
                Text("Ses Motoru")
            } footer: {
                Text(
                    selectedEngine.isCloudProvider
                        ? selectedEngine.freeTierBadge
                        : "Cihaz içi Apple motoru ücretsizdir ve API anahtarı gerektirmez."
                )
                .fixedSize(horizontal: false, vertical: true)
            }

            if selectedEngine.isCloudProvider {
                Section {
                    HStack(spacing: 8) {
                        SecureField(selectedEngine.apiKeyPlaceholder, text: $apiKeyInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if viewModel.hasAPIKey(for: selectedEngine) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(.green)
                                .accessibilityLabel("Anahtar kayıtlı")
                        }

                        Button {
                            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                                apiKeyInput = clip
                                keySavedFeedback = "Panodan yapıştırıldı."
                            } else {
                                keySavedFeedback = "Panoda metin bulunamadı."
                            }
                        } label: {
                            Image(systemName: "doc.on.clipboard")
                                .font(.subheadline)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Panodan Yapıştır")
                    }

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
                                    keySavedFeedback = "Bölge (\(viewModel.azureRegion)) kaydedildi."
                                }
                        }
                    }

                    HStack(spacing: 14) {
                        Button("Kaydet") {
                            if selectedEngine.requiresRegion {
                                viewModel.saveAzureRegion(azureRegionInput)
                            }
                            if viewModel.saveAPIKey(apiKeyInput, for: selectedEngine) {
                                apiKeyInput = ""
                                keySavedFeedback = "\(selectedEngine.shortDisplayName) anahtarı Keychain'e kaydedildi."
                            } else {
                                keySavedFeedback = "Kaydedilemedi. Cihaz kilidini açıp tekrar deneyin."
                            }
                        }
                        .buttonStyle(.borderless)
                        .fontWeight(.semibold)
                        .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if viewModel.hasAPIKey(for: selectedEngine) {
                            Button("Sil", role: .destructive) {
                                viewModel.deleteAPIKey(for: selectedEngine)
                                keySavedFeedback = "\(selectedEngine.shortDisplayName) anahtarı silindi."
                            }
                            .buttonStyle(.borderless)
                        }

                        Spacer()

                        if let consoleURL = selectedEngine.apiKeyConsoleURL {
                            Link(destination: consoleURL) {
                                Label("Anahtar Al", systemImage: "arrow.up.right")
                                    .font(.subheadline)
                            }
                        }
                    }

                    if let feedback = keySavedFeedback {
                        Text(feedback)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    Text("\(selectedEngine.shortDisplayName) API")
                } footer: {
                    Text(selectedEngine.apiKeyGuideText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    let snap = viewModel.cloudUsageStore.snapshot(for: selectedEngine)
                    let usedMin = viewModel.cloudUsageStore.usedMinutes(for: selectedEngine)
                    let spendUSD = viewModel.cloudUsageStore.estimatedSpendUSD(for: selectedEngine)
                    let remainingMin = viewModel.cloudUsageStore.remainingFreeMinutes(for: selectedEngine)
                    let progress = viewModel.cloudUsageStore.quotaProgress(for: selectedEngine)
                    let overLimit = viewModel.cloudUsageStore.isOverLimit(for: selectedEngine)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Tahmini Kullanım")
                                .font(.subheadline)
                            Spacer()
                            Text(String(format: "%.1f dk · ~$%.2f", usedMin, spendUSD))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(overLimit ? .red : .secondary)
                        }

                        ProgressView(value: progress)
                            .tint(overLimit ? .red : .accentColor)

                        HStack {
                            if snap.spendingLimitUSD > 0 {
                                Text(String(format: "Limit: $%.0f", snap.spendingLimitUSD))
                            } else {
                                Text(String(format: "Ücretsiz kalan: ~%.0f dk", remainingMin))
                            }
                            Spacer()
                            Text(String(format: "~$%.2f/saat", selectedEngine.estimatedHourlyCostUSD))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    if overLimit {
                        Label("Kota sınırına ulaşıldı. Apple motoruna geçebilir veya paneli kontrol edebilirsin.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    DisclosureGroup("Kota ve Limit Ayarları", isExpanded: $showQuotaDetails) {
                        Stepper(
                            value: Binding(
                                get: { snap.spendingLimitUSD },
                                set: { viewModel.setSpendingLimitUSD($0, for: selectedEngine) }
                            ),
                            in: 0...300,
                            step: 5
                        ) {
                            HStack {
                                Text("Uyarı Limiti")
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
                                        viewModel.isFetchingLiveQuota ? "Sorgulanıyor..." : "Canlı Krediyi Sorgula",
                                        systemImage: "arrow.clockwise"
                                    )
                                    Spacer()
                                    if viewModel.isFetchingLiveQuota {
                                        ProgressView()
                                    }
                                }
                            }
                            .disabled(viewModel.isFetchingLiveQuota)

                            if let live = viewModel.liveQuotaInfo {
                                Label(live.summary, systemImage: "checkmark.circle.fill")
                                    .font(.caption)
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
                                    Label("Fatura Paneli", systemImage: "creditcard")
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
                    }
                } header: {
                    Text("Kullanım ve Kota")
                } footer: {
                    Text("Dinleme süresinden tahmini maliyet hesaplanır.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section {
                HStack(spacing: 8) {
                    SecureField("Gemini API Anahtarı", text: $geminiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    if viewModel.hasGeminiKey {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                            .accessibilityLabel("Gemini anahtarı kayıtlı")
                    }

                    Button {
                        if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                            geminiKeyInput = clip
                            geminiSavedFeedback = "Panodan yapıştırıldı."
                        } else {
                            geminiSavedFeedback = "Panoda metin bulunamadı."
                        }
                    } label: {
                        Image(systemName: "doc.on.clipboard")
                            .font(.subheadline)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Panodan Yapıştır")
                }

                HStack(spacing: 14) {
                    Button("Kaydet") {
                        if viewModel.saveGeminiKey(geminiKeyInput) {
                            geminiKeyInput = ""
                            geminiSavedFeedback = "Gemini anahtarı Keychain'e kaydedildi."
                        } else {
                            geminiSavedFeedback = "Gemini anahtarı kaydedilemedi."
                        }
                    }
                    .buttonStyle(.borderless)
                    .fontWeight(.semibold)
                    .disabled(geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if viewModel.hasGeminiKey {
                        Button("Sil", role: .destructive) {
                            viewModel.deleteGeminiKey()
                            geminiSavedFeedback = "Gemini anahtarı silindi."
                        }
                        .buttonStyle(.borderless)
                    }

                    Spacer()

                    if let geminiURL = URL(string: "https://aistudio.google.com/apikey") {
                        Link(destination: geminiURL) {
                            Label("Anahtar Al", systemImage: "arrow.up.right")
                                .font(.subheadline)
                        }
                    }
                }

                if let feedback = geminiSavedFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Toggle(isOn: $draftSettings.autoFetchAIMeaning) {
                    SettingsRowLabel("Kelimeye Basınca AI Açıklasın", systemImage: "sparkles", color: .blue)
                }
                .disabled(!viewModel.hasGeminiKey)
            } header: {
                Text("Yapay Zekâ (Gemini)")
            } footer: {
                Text("Etkinleştirildiğinde seçilen kelime bağlamı Gemini API'ye gönderilir.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Picker(selection: $draftSettings.turnAIProvider) {
                    ForEach(TurnAIProviderPreference.allCases) { pref in
                        Text(pref.rawValue).tag(pref)
                    }
                } label: {
                    SettingsRowLabel("Sıra Uyarısı Motoru", systemImage: "bolt.shield.fill", color: .orange)
                }

                DisclosureGroup("Groq & Cloudflare Anahtarları", isExpanded: $showTurnAIProviders) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            SecureField("Groq API Anahtarı (gsk_...)", text: $groqKeyInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            if viewModel.hasGroqKey {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.green)
                            }
                            Button {
                                if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                                    groqKeyInput = clip
                                    groqSavedFeedback = "Panodan yapıştırıldı."
                                }
                            } label: {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.subheadline)
                            }
                            .buttonStyle(.borderless)
                        }

                        HStack(spacing: 14) {
                            Button("Kaydet") {
                                if viewModel.saveGroqKey(groqKeyInput) {
                                    groqKeyInput = ""
                                    groqSavedFeedback = "Groq anahtarı Keychain'e kaydedildi."
                                } else {
                                    groqSavedFeedback = "Groq anahtarı kaydedilemedi."
                                }
                            }
                            .buttonStyle(.borderless)
                            .fontWeight(.semibold)
                            .disabled(groqKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            if viewModel.hasGroqKey {
                                Button("Sil", role: .destructive) {
                                    viewModel.deleteGroqKey()
                                    groqSavedFeedback = "Groq anahtarı silindi."
                                }
                                .buttonStyle(.borderless)
                            }
                            Spacer()
                            if let groqURL = URL(string: "https://console.groq.com/keys") {
                                Link(destination: groqURL) {
                                    Label("Anahtar Al", systemImage: "arrow.up.right")
                                        .font(.caption)
                                }
                            }
                        }

                        if let feedback = groqSavedFeedback {
                            Text(feedback)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            TextField("Cloudflare Account ID", text: $cfAccountIDInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.subheadline.monospaced())
                            if viewModel.hasCloudflareKey {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.green)
                            }
                        }

                        HStack(spacing: 8) {
                            SecureField("Cloudflare API Token", text: $cfTokenInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button {
                                if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                                    cfTokenInput = clip
                                    cfSavedFeedback = "Token panodan yapıştırıldı."
                                }
                            } label: {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.subheadline)
                            }
                            .buttonStyle(.borderless)
                        }

                        HStack(spacing: 14) {
                            Button("Kaydet") {
                                if viewModel.saveCloudflareCredentials(token: cfTokenInput, accountID: cfAccountIDInput) {
                                    cfTokenInput = ""
                                    cfSavedFeedback = "Cloudflare bilgileri Keychain'e kaydedildi."
                                } else {
                                    cfSavedFeedback = "Hem Account ID hem API Token gerekli."
                                }
                            }
                            .buttonStyle(.borderless)
                            .fontWeight(.semibold)
                            .disabled(
                                cfTokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                cfAccountIDInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            )

                            if viewModel.hasCloudflareKey {
                                Button("Sil", role: .destructive) {
                                    viewModel.deleteCloudflareCredentials()
                                    cfAccountIDInput = ""
                                    cfSavedFeedback = "Cloudflare bilgileri silindi."
                                }
                                .buttonStyle(.borderless)
                            }
                            Spacer()
                            if let cfURL = URL(string: "https://dash.cloudflare.com/profile/api-tokens") {
                                Link(destination: cfURL) {
                                    Label("Token Al", systemImage: "arrow.up.right")
                                        .font(.caption)
                                }
                            }
                        }

                        if let feedback = cfSavedFeedback {
                            Text(feedback)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Sıra Uyarısı Yapay Zekâsı")
            } footer: {
                Text("Yalnızca sıra/isim uyarısı içindir. Otomatik modda kayıtlı anahtarlar Groq → Cloudflare → Gemini sırasıyla hız ve kota korumalı çalışır.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Okuma Hızı")
                        Spacer()
                        Text("\(Int(draftSettings.simulatorWPM)) WPM")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $draftSettings.simulatorWPM, in: 80...300, step: 10)
                }
                .padding(.vertical, 1)

                Toggle("Kelime Atlama Testi", isOn: $draftSettings.simulatorSkipWords)
            } header: {
                Text("Simülasyon")
            } footer: {
                Text("Mikrofon kullanmadan takip akışını test eder.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Servisler ve API")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            azureRegionInput = viewModel.azureRegion
            cfAccountIDInput = viewModel.loadSavedCloudflareAccountID()
        }
        .onChange(of: draftSettings.sttEngine) { _, _ in
            apiKeyInput = ""
            keySavedFeedback = nil
            showQuotaDetails = false
            viewModel.liveQuotaInfo = nil
            viewModel.liveQuotaError = nil
        }
    }
}

// MARK: - Alt Sayfa 4: Yedekleme ve Veri Güvenliği
struct BackupSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Binding var draftSettings: AppSettings

    @State private var showBackupImporter: Bool = false
    @State private var cachedBackupDoc: BackupExportDocument = BackupExportDocument(data: Data())
    @State private var importFeedbackTitle: String = ""
    @State private var importFeedbackMessage: String = ""
    @State private var showImportFeedbackAlert: Bool = false
    @State private var lastStatusMessage: String?
    @State private var lastStatusIsError: Bool = false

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

            if let lastStatusMessage {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: lastStatusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(lastStatusIsError ? .orange : .green)
                        Text(lastStatusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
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
            allowedContentTypes: [.json, .plainText, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                switch viewModel.importBackup(from: url) {
                case .success(let summary):
                    draftSettings = viewModel.settings
                    cachedBackupDoc = viewModel.exportBackupDocument()
                    let msg = "Ayarlar, \(summary.progressCount) PDF ilerlemesi, \(summary.historyCount) okuma oturumu ve \(summary.vocabularyCount) kelime başarıyla geri yüklendi."
                    lastStatusMessage = msg
                    lastStatusIsError = false
                    importFeedbackTitle = "Yedek Geri Yüklendi"
                    importFeedbackMessage = msg
                    showImportFeedbackAlert = true
                case .failure(let error):
                    let msg = error.localizedDescription
                    lastStatusMessage = "Yüklenemedi: \(msg)"
                    lastStatusIsError = true
                    importFeedbackTitle = "Yedek Geri Yüklenemedi"
                    importFeedbackMessage = msg
                    showImportFeedbackAlert = true
                }
            case .failure(let error):
                let msg = "Dosya seçilemedi: \(error.localizedDescription)"
                lastStatusMessage = msg
                lastStatusIsError = true
                importFeedbackTitle = "Dosya Seçilemedi"
                importFeedbackMessage = msg
                showImportFeedbackAlert = true
            }
        }
        .alert(importFeedbackTitle, isPresented: $showImportFeedbackAlert) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(importFeedbackMessage)
        }
    }
}
