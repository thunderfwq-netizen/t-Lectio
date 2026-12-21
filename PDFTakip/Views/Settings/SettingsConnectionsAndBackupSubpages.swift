import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Kategori 5: Servisler ve API
struct APIsAndDemoSettingsSubpage: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.openURL) private var openURL
    @Binding var draftSettings: AppSettings

    private enum AIProviderSlot: String, Identifiable {
        case gemini
        case groq
        case cloudflare
        var id: String { rawValue }
    }

    @State private var apiKeyInput: String = ""
    @State private var azureRegionInput: String = ""
    @State private var keySavedFeedback: (message: String, isError: Bool)?

    @State private var geminiKeyInput: String = ""
    @State private var geminiSavedFeedback: (message: String, isError: Bool)?

    @State private var groqKeyInput: String = ""
    @State private var groqSavedFeedback: (message: String, isError: Bool)?

    @State private var cfAccountIDInput: String = ""
    @State private var cfTokenInput: String = ""
    @State private var cfSavedFeedback: (message: String, isError: Bool)?

    @State private var showSTTKeyEditor: Bool = false
    @State private var showQuotaDetails: Bool = false
    @State private var expandedAIProvider: AIProviderSlot? = nil
    @State private var showSimulatorControls: Bool = false

    private var selectedEngine: STTEngineMode {
        draftSettings.sttEngine
    }

    private var isSTTReady: Bool {
        !selectedEngine.isCloudProvider || viewModel.hasAPIKey(for: selectedEngine)
    }

    private var activeTurnAICount: Int {
        [viewModel.hasGroqKey, viewModel.hasCloudflareKey, viewModel.hasGeminiKey]
            .filter { $0 }
            .count
    }

    var body: some View {
        let _ = viewModel.cloudUsageTick

        Form {
            // MARK: 1. Bağlantı Özeti
            Section {
                connectionOverviewCard
            }

            // MARK: 2. Ses Tanıma (STT)
            Section {
                Picker(selection: $draftSettings.sttEngine) {
                    ForEach(STTEngineMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                } label: {
                    SettingsRowLabel("Aktif Ses Motoru", systemImage: "waveform", color: .blue)
                }

                if selectedEngine.isCloudProvider {
                    sttCredentialRow
                    sttQuotaRow
                }
            } header: {
                Text("Ses Tanıma (STT)")
            } footer: {
                Text(
                    selectedEngine.isCloudProvider
                        ? selectedEngine.apiKeyGuideText
                        : "Cihaz içi Apple motoru tamamen ücretsizdir, internetsiz çalışır ve API anahtarı gerektirmez."
                )
                .fixedSize(horizontal: false, vertical: true)
            }

            // MARK: 3. Yapay Zekâ Sağlayıcıları
            Section {
                geminiProviderRow
                groqProviderRow
                cloudflareProviderRow
            } header: {
                Text("Yapay Zekâ Anahtarları")
            } footer: {
                Text("Tüm anahtarlar iOS Keychain içinde şifreli saklanır. Yapılandırmak istediğin sağlayıcıya dokun.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            // MARK: 4. Yapay Zekâ Yönlendirme & Davranış
            Section {
                Picker(selection: $draftSettings.turnAIProvider) {
                    ForEach(TurnAIProviderPreference.allCases) { pref in
                        Text(pref.rawValue).tag(pref)
                    }
                } label: {
                    SettingsRowLabel("Sıra Uyarısı Motoru", systemImage: "bolt.shield.fill", color: .orange)
                }

                turnAIChainRow

                Toggle(isOn: $draftSettings.autoFetchAIMeaning) {
                    SettingsRowLabel("Kelimeye Basınca AI Açıklasın", systemImage: "sparkles", color: .indigo)
                }
                .disabled(!viewModel.hasGeminiKey)
            } header: {
                Text("Yapay Zekâ Davranışı")
            } footer: {
                Text("Otomatik modda sıra uyarısı yalnızca kayıtlı anahtarlar üzerinden Groq → Cloudflare → Gemini sırasıyla çalışır. Kelime açıklaması için Gemini anahtarı gerekir.")
                    .fixedSize(horizontal: false, vertical: true)
            }

            // MARK: 5. Okuma Simülatörü (Kompakt)
            Section {
                DisclosureGroup(isExpanded: $showSimulatorControls) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Okuma Hızı")
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(draftSettings.simulatorWPM)) WPM")
                                .font(.subheadline.monospacedDigit().weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $draftSettings.simulatorWPM, in: 80...300, step: 10)
                    }
                    .padding(.vertical, 2)

                    Toggle("Kelime Atlama Testi", isOn: $draftSettings.simulatorSkipWords)
                } label: {
                    SettingsRowLabel("Okuma Simülatörü", systemImage: "gauge.with.dots.needle.67percent", color: .purple)
                }
            } header: {
                Text("Test ve Geliştirme")
            } footer: {
                Text("Mikrofon kullanmadan canlı takip akışını test etmeni sağlar.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Servisler ve API")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            azureRegionInput = viewModel.azureRegion
            cfAccountIDInput = viewModel.loadSavedCloudflareAccountID()
            showSTTKeyEditor = selectedEngine.isCloudProvider && !viewModel.hasAPIKey(for: selectedEngine)
        }
        .onChange(of: draftSettings.sttEngine) { _, newEngine in
            apiKeyInput = ""
            keySavedFeedback = nil
            showQuotaDetails = false
            viewModel.liveQuotaInfo = nil
            viewModel.liveQuotaError = nil
            withAnimation(.snappy(duration: 0.22)) {
                showSTTKeyEditor = newEngine.isCloudProvider && !viewModel.hasAPIKey(for: newEngine)
            }
        }
    }

    // MARK: - Üst Bağlantı Özeti Kartı
    private var connectionOverviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Bağlantı Durumu")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                Label("Keychain", systemImage: "lock.shield.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            }

            HStack(spacing: 8) {
                overviewStatusTile(
                    title: "Ses Motoru",
                    value: selectedEngine.shortDisplayName,
                    isActive: isSTTReady,
                    activeColor: .blue,
                    statusLabel: selectedEngine.isCloudProvider ? (isSTTReady ? "Hazır" : "Anahtar Yok") : "Cihaz İçi"
                )

                overviewStatusTile(
                    title: "Kelime AI",
                    value: "Gemini",
                    isActive: viewModel.hasGeminiKey,
                    activeColor: .indigo,
                    statusLabel: viewModel.hasGeminiKey ? "Bağlı" : "Kurulmadı"
                )

                overviewStatusTile(
                    title: "Sıra AI",
                    value: activeTurnAICount > 0 ? "\(activeTurnAICount)/3 Aktif" : "Yerel",
                    isActive: activeTurnAICount > 0,
                    activeColor: .orange,
                    statusLabel: activeTurnAICount > 0 ? "Aktif" : "Anahtar Yok"
                )
            }
        }
        .padding(.vertical, 4)
    }

    private func overviewStatusTile(
        title: String,
        value: String,
        isActive: Bool,
        activeColor: Color,
        statusLabel: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            HStack(spacing: 4) {
                Circle()
                    .fill(isActive ? Color.green : Color.orange.opacity(0.85))
                    .frame(width: 6, height: 6)
                Text(statusLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(isActive ? .secondary : activeColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(Color(.tertiarySystemFill).opacity(0.7), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - Bulut STT API Kartı
    private var sttCredentialRow: some View {
        let hasKey = viewModel.hasAPIKey(for: selectedEngine)

        return DisclosureGroup(isExpanded: $showSTTKeyEditor) {
            VStack(alignment: .leading, spacing: 10) {
                keychainSecureField(
                    placeholder: selectedEngine.apiKeyPlaceholder,
                    text: $apiKeyInput,
                    onPaste: {
                        if let clip = readClipboard() {
                            apiKeyInput = clip
                            keySavedFeedback = ("Panodan yapıştırıldı.", false)
                        } else {
                            keySavedFeedback = ("Panoda metin bulunamadı.", true)
                        }
                    }
                )

                if selectedEngine.requiresRegion {
                    HStack(spacing: 8) {
                        Image(systemName: "globe")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(width: 18)

                        TextField("Azure Bölge (ör. westeurope)", text: $azureRegionInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.subheadline.monospaced())
                            .onSubmit {
                                viewModel.saveAzureRegion(azureRegionInput)
                                keySavedFeedback = ("Bölge (\(viewModel.azureRegion)) kaydedildi.", false)
                            }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                credentialActionBar(
                    canSave: !apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    hasExistingKey: hasKey,
                    consoleURL: selectedEngine.apiKeyConsoleURL,
                    consoleLabel: "Anahtar Al",
                    onSave: {
                        if selectedEngine.requiresRegion {
                            viewModel.saveAzureRegion(azureRegionInput)
                        }
                        if viewModel.saveAPIKey(apiKeyInput, for: selectedEngine) {
                            apiKeyInput = ""
                            keySavedFeedback = ("\(selectedEngine.shortDisplayName) anahtarı kaydedildi.", false)
                        } else {
                            keySavedFeedback = ("Kaydedilemedi. Cihaz kilidini açıp tekrar dene.", true)
                        }
                    },
                    onDelete: {
                        viewModel.deleteAPIKey(for: selectedEngine)
                        keySavedFeedback = ("\(selectedEngine.shortDisplayName) anahtarı silindi.", false)
                    }
                )

                if let feedback = keySavedFeedback {
                    feedbackBanner(feedback.message, isError: feedback.isError)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        } label: {
            providerHeaderRow(
                title: "\(selectedEngine.shortDisplayName) API Anahtarı",
                subtitle: selectedEngine.freeTierBadge,
                systemImage: "key.fill",
                color: .blue,
                isConnected: hasKey,
                disconnectedLabel: "Gerekli"
            )
        }
    }

    // MARK: - Bulut STT Kullanım & Kota Satırı
    private var sttQuotaRow: some View {
        let snap = viewModel.cloudUsageStore.snapshot(for: selectedEngine)
        let usedMin = viewModel.cloudUsageStore.usedMinutes(for: selectedEngine)
        let spendUSD = viewModel.cloudUsageStore.estimatedSpendUSD(for: selectedEngine)
        let remainingMin = viewModel.cloudUsageStore.remainingFreeMinutes(for: selectedEngine)
        let progress = viewModel.cloudUsageStore.quotaProgress(for: selectedEngine)
        let overLimit = viewModel.cloudUsageStore.isOverLimit(for: selectedEngine)

        return DisclosureGroup(isExpanded: $showQuotaDetails) {
            VStack(alignment: .leading, spacing: 10) {
                if overLimit {
                    Label(
                        "Kota sınırına ulaşıldı. Apple motoruna geçebilir veya fatura panelini kontrol edebilirsin.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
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
                        Text("Uyarı Limiti")
                            .font(.subheadline)
                        Spacer()
                        Text(snap.spendingLimitUSD == 0 ? "Ücretsiz Kota" : String(format: "$%.0f", snap.spendingLimitUSD))
                            .font(.subheadline.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                if selectedEngine.supportsLiveQuotaCheck && viewModel.hasAPIKey(for: selectedEngine) {
                    Button {
                        viewModel.refreshLiveQuota(for: selectedEngine)
                    } label: {
                        HStack(spacing: 8) {
                            Label(
                                viewModel.isFetchingLiveQuota ? "Sorgulanıyor..." : "Canlı Krediyi Sorgula",
                                systemImage: "arrow.clockwise"
                            )
                            .font(.subheadline)
                            Spacer()
                            if viewModel.isFetchingLiveQuota {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(viewModel.isFetchingLiveQuota)

                    if let live = viewModel.liveQuotaInfo {
                        feedbackBanner(live.summary, isError: false)
                    } else if let err = viewModel.liveQuotaError {
                        feedbackBanner(err, isError: true)
                    }
                }

                HStack {
                    if let billingURL = selectedEngine.billingDashboardURL {
                        Button {
                            openURL(billingURL)
                        } label: {
                            Label("Fatura Paneli", systemImage: "creditcard")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.borderless)
                    }

                    Spacer()

                    Button(role: .destructive) {
                        viewModel.resetCloudUsage(for: selectedEngine)
                    } label: {
                        Label("Sayacı Sıfırla", systemImage: "arrow.counterclockwise")
                            .font(.caption.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 2)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Kullanım ve Kota")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(String(format: "%.1f dk · ~$%.2f", usedMin, spendUSD))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(overLimit ? .red : .secondary)
                }

                ProgressView(value: progress)
                    .tint(overLimit ? .red : .blue)

                HStack {
                    if snap.spendingLimitUSD > 0 {
                        Text(String(format: "Limit: $%.0f", snap.spendingLimitUSD))
                    } else {
                        Text(String(format: "Ücretsiz kalan: ~%.0f dk", remainingMin))
                    }
                    Spacer()
                    Text(String(format: "~$%.2f/saat", selectedEngine.estimatedHourlyCostUSD))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - AI Sağlayıcı Satırları (Accordion)
    private func providerExpansionBinding(_ slot: AIProviderSlot) -> Binding<Bool> {
        Binding(
            get: { expandedAIProvider == slot },
            set: { isOpen in
                withAnimation(.snappy(duration: 0.22)) {
                    expandedAIProvider = isOpen ? slot : (expandedAIProvider == slot ? nil : expandedAIProvider)
                }
            }
        )
    }

    private var geminiProviderRow: some View {
        DisclosureGroup(isExpanded: providerExpansionBinding(.gemini)) {
            VStack(alignment: .leading, spacing: 10) {
                keychainSecureField(
                    placeholder: "Gemini API Anahtarı (AIza...)",
                    text: $geminiKeyInput,
                    onPaste: {
                        if let clip = readClipboard() {
                            geminiKeyInput = clip
                            geminiSavedFeedback = ("Panodan yapıştırıldı.", false)
                        } else {
                            geminiSavedFeedback = ("Panoda metin bulunamadı.", true)
                        }
                    }
                )

                credentialActionBar(
                    canSave: !geminiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    hasExistingKey: viewModel.hasGeminiKey,
                    consoleURL: URL(string: "https://aistudio.google.com/apikey"),
                    consoleLabel: "Anahtar Al",
                    onSave: {
                        if viewModel.saveGeminiKey(geminiKeyInput) {
                            geminiKeyInput = ""
                            geminiSavedFeedback = ("Gemini anahtarı Keychain'e kaydedildi.", false)
                        } else {
                            geminiSavedFeedback = ("Gemini anahtarı kaydedilemedi.", true)
                        }
                    },
                    onDelete: {
                        viewModel.deleteGeminiKey()
                        geminiSavedFeedback = ("Gemini anahtarı silindi.", false)
                    }
                )

                if let feedback = geminiSavedFeedback {
                    feedbackBanner(feedback.message, isError: feedback.isError)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        } label: {
            providerHeaderRow(
                title: "Google Gemini",
                subtitle: "Kelime anlamı & yedek sıra AI",
                systemImage: "sparkles",
                color: .indigo,
                isConnected: viewModel.hasGeminiKey,
                disconnectedLabel: "Kurulmadı"
            )
        }
    }

    private var groqProviderRow: some View {
        DisclosureGroup(isExpanded: providerExpansionBinding(.groq)) {
            VStack(alignment: .leading, spacing: 10) {
                keychainSecureField(
                    placeholder: "Groq API Anahtarı (gsk_...)",
                    text: $groqKeyInput,
                    onPaste: {
                        if let clip = readClipboard() {
                            groqKeyInput = clip
                            groqSavedFeedback = ("Panodan yapıştırıldı.", false)
                        } else {
                            groqSavedFeedback = ("Panoda metin bulunamadı.", true)
                        }
                    }
                )

                credentialActionBar(
                    canSave: !groqKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    hasExistingKey: viewModel.hasGroqKey,
                    consoleURL: URL(string: "https://console.groq.com/keys"),
                    consoleLabel: "Anahtar Al",
                    onSave: {
                        if viewModel.saveGroqKey(groqKeyInput) {
                            groqKeyInput = ""
                            groqSavedFeedback = ("Groq anahtarı Keychain'e kaydedildi.", false)
                        } else {
                            groqSavedFeedback = ("Groq anahtarı kaydedilemedi.", true)
                        }
                    },
                    onDelete: {
                        viewModel.deleteGroqKey()
                        groqSavedFeedback = ("Groq anahtarı silindi.", false)
                    }
                )

                if let feedback = groqSavedFeedback {
                    feedbackBanner(feedback.message, isError: feedback.isError)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        } label: {
            providerHeaderRow(
                title: "Groq",
                subtitle: "Ultra hızlı sıra uyarısı (~180 ms)",
                systemImage: "bolt.fill",
                color: .orange,
                isConnected: viewModel.hasGroqKey,
                disconnectedLabel: "Opsiyonel"
            )
        }
    }

    private var cloudflareProviderRow: some View {
        DisclosureGroup(isExpanded: providerExpansionBinding(.cloudflare)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "person.text.rectangle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(width: 18)

                    TextField("Cloudflare Account ID", text: $cfAccountIDInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.subheadline.monospaced())
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                keychainSecureField(
                    placeholder: "Cloudflare API Token",
                    text: $cfTokenInput,
                    onPaste: {
                        if let clip = readClipboard() {
                            cfTokenInput = clip
                            cfSavedFeedback = ("Token panodan yapıştırıldı.", false)
                        } else {
                            cfSavedFeedback = ("Panoda metin bulunamadı.", true)
                        }
                    }
                )

                credentialActionBar(
                    canSave: !cfTokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                             !cfAccountIDInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    hasExistingKey: viewModel.hasCloudflareKey,
                    consoleURL: URL(string: "https://dash.cloudflare.com/profile/api-tokens"),
                    consoleLabel: "Token Al",
                    onSave: {
                        if viewModel.saveCloudflareCredentials(token: cfTokenInput, accountID: cfAccountIDInput) {
                            cfTokenInput = ""
                            cfSavedFeedback = ("Cloudflare bilgileri Keychain'e kaydedildi.", false)
                        } else {
                            cfSavedFeedback = ("Hem Account ID hem API Token gerekli.", true)
                        }
                    },
                    onDelete: {
                        viewModel.deleteCloudflareCredentials()
                        cfAccountIDInput = ""
                        cfSavedFeedback = ("Cloudflare bilgileri silindi.", false)
                    }
                )

                if let feedback = cfSavedFeedback {
                    feedbackBanner(feedback.message, isError: feedback.isError)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        } label: {
            providerHeaderRow(
                title: "Cloudflare Workers AI",
                subtitle: "Yedek hızlı sıra uyarısı",
                systemImage: "cloud.bolt.fill",
                color: .teal,
                isConnected: viewModel.hasCloudflareKey,
                disconnectedLabel: "Opsiyonel"
            )
        }
    }

    // MARK: - Sıra AI Öncelik Zinciri
    private var turnAIChainRow: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Aktif Yedekleme Zinciri")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                chainNodePill("Groq", active: viewModel.hasGroqKey)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                chainNodePill("Cloudflare", active: viewModel.hasCloudflareKey)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                chainNodePill("Gemini", active: viewModel.hasGeminiKey)
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 2)
    }

    private func chainNodePill(_ name: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(active ? Color.green : Color.secondary.opacity(0.35))
                .frame(width: 6, height: 6)
            Text(name)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(active ? .primary : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            active ? Color.green.opacity(0.12) : Color(.tertiarySystemFill),
            in: Capsule()
        )
    }

    // MARK: - Ortak Profesyonel UI Bileşenleri
    private func providerHeaderRow(
        title: String,
        subtitle: String,
        systemImage: String,
        color: Color,
        isConnected: Bool,
        disconnectedLabel: String
    ) -> some View {
        HStack(spacing: 11) {
            SettingsIconBadge(systemName: systemImage, color: color)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            HStack(spacing: 4) {
                Circle()
                    .fill(isConnected ? Color.green : Color.secondary.opacity(0.45))
                    .frame(width: 6, height: 6)
                Text(isConnected ? "Bağlı" : disconnectedLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isConnected ? .green : .secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                isConnected ? Color.green.opacity(0.12) : Color(.tertiarySystemFill),
                in: Capsule()
            )
        }
        .padding(.vertical, 2)
    }

    private func keychainSecureField(
        placeholder: String,
        text: Binding<String>,
        onPaste: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "key.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 18)

            SecureField(placeholder, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.subheadline)

            Button(action: onPaste) {
                Label("Yapıştır", systemImage: "doc.on.clipboard")
                    .font(.caption.weight(.medium))
                    .labelStyle(.iconOnly)
                    .padding(6)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Panodan Yapıştır")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func credentialActionBar(
        canSave: Bool,
        hasExistingKey: Bool,
        consoleURL: URL?,
        consoleLabel: String,
        onSave: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Button(action: onSave) {
                Label("Kaydet", systemImage: "checkmark")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(!canSave)

            if hasExistingKey {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Anahtarı Sil")
            }

            Spacer(minLength: 4)

            if let consoleURL {
                Button {
                    openURL(consoleURL)
                } label: {
                    Label(consoleLabel, systemImage: "arrow.up.right")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func feedbackBanner(_ message: String, isError: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(isError ? .orange : .green)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }

    private func readClipboard() -> String? {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !clip.isEmpty else { return nil }
        return clip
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
