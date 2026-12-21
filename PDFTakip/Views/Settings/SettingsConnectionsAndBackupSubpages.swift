import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Kategori 5: API Anahtarları ve Demo
struct APIsAndDemoSettingsSubpage: View {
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
