import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.scenePhase) private var scenePhase

    private enum ActiveLocalSheet: String, Identifiable {
        case pageJump
        case menuHub
        case settings
        case learningIntelligence
        var id: String { rawValue }
    }

    @State private var showFileImporter = false
    @State private var activeLocalSheet: ActiveLocalSheet?
    @State private var zoomCommand: PDFZoomCommand? = nil
    @State private var zoomCommandSeq: Int = 0
    @State private var currentZoomPercent: Int = 100
    @State private var isZoomMenuExpanded: Bool = false

    var body: some View {
        @Bindable var bindableVM = viewModel
        NavigationStack {
            mainStageView
                .background(viewModel.settings.theme.backgroundColor.ignoresSafeArea())
                .navigationTitle(viewModel.extractedDoc?.fileName ?? "t'Lectio")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItemGroup(placement: .navigationBarLeading) {
                        leadingToolbarItems
                    }
                    ToolbarItem(placement: .principal) {
                        Picker("Görünüm", selection: $bindableVM.viewMode) {
                            ForEach(ReaderViewMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(minWidth: 132, maxWidth: 152)
                        .accessibilityIdentifier("viewModePicker")
                    }
                    ToolbarItemGroup(placement: .navigationBarTrailing) {
                        trailingToolbarItems
                    }
                }
                .fileImporter(
                    isPresented: $showFileImporter,
                    allowedContentTypes: [.pdf],
                    allowsMultipleSelection: true
                ) { result in
                    switch result {
                    case .success(let urls):
                        viewModel.importPDFs(from: urls)
                    case .failure(let error):
                        viewModel.alertMessage = "Dosya seçilemedi: \(error.localizedDescription)"
                        viewModel.showAlert = true
                    }
                }
                .sheet(item: $activeLocalSheet) { sheet in
                    switch sheet {
                    case .pageJump:
                        PageJumpSheet()
                            .environment(viewModel)
                            .presentationDetents([.medium, .large])
                            .presentationDragIndicator(.visible)
                    case .menuHub:
                        MenuHubSheet()
                            .environment(viewModel)
                            .presentationDragIndicator(.visible)
                    case .settings:
                        SettingsSheet()
                            .environment(viewModel)
                            .presentationDragIndicator(.visible)
                    case .learningIntelligence:
                        LearningIntelligenceView()
                            .environment(viewModel)
                            .presentationDragIndicator(.visible)
                    }
                }
                .background {
                    ZStack {
                        PiPHostLayerView(displayLayer: viewModel.pipManager.displayLayer)
                            .frame(width: 320, height: 130)
                            .allowsHitTesting(false)

                        Color.clear
                            .sheet(isPresented: $bindableVM.showLibrarySheet) {
                                LibrarySheet()
                                    .environment(viewModel)
                                    .presentationDragIndicator(.visible)
                            }

                        Color.clear
                            .sheet(item: $bindableVM.selectedTokenForVocab) { token in
                                AddVocabularyNoteSheet(token: token) { note in
                                    viewModel.addVocabularyItem(token: token, note: note)
                                }
                                .environment(viewModel)
                                .presentationDetents([.medium, .large])
                                .presentationDragIndicator(.visible)
                            }

                        Color.clear
                            .sheet(isPresented: $bindableVM.showManualOCRPageSheet) {
                                if let failedPage = viewModel.pendingFailedOCRPages.first {
                                    ManualOCRPageSheet(
                                        pageNumber: failedPage + 1,
                                        onSave: { text in
                                            viewModel.applyManualText(text, forPageIndex: failedPage)
                                        },
                                        onSkip: {
                                            viewModel.skipFailedOCRPage(failedPage)
                                        }
                                    )
                                    .presentationDetents([.medium, .large])
                                    .presentationDragIndicator(.visible)
                                } else {
                                    Color.clear
                                        .onAppear {
                                            viewModel.showManualOCRPageSheet = false
                                        }
                                }
                            }
                    }
                }
                .alert("Bilgi", isPresented: $bindableVM.showAlert) {
                    Button("Tamam", role: .cancel) {}
                } message: {
                    Text(viewModel.alertMessage ?? "")
                }
                .onChange(of: viewModel.viewMode) { _, _ in
                    viewModel.syncCurrentWordForModeSwitch()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    viewModel.handleScenePhaseChange(newPhase)
                }
                .overlay(alignment: .top) {
                    if viewModel.isNameAlertActive {
                        turnAlertBanner
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.82), value: viewModel.isNameAlertActive)
        }
    }

    private var dynamicReaderBottomInset: CGFloat {
        let hasLiveStatus = viewModel.isImportingPDF
            || viewModel.isListening
            || viewModel.isSimulating
            || viewModel.isOffTextSpeechDetected
        let hasFailedPage = !viewModel.pendingFailedOCRPages.isEmpty
        if hasFailedPage && hasLiveStatus {
            return 250
        } else if hasFailedPage {
            return 216
        } else if hasLiveStatus {
            return 168
        }
        return 132
    }

    private var mainStageView: some View {
        ZStack(alignment: .bottom) {
            readerContentArea

            if viewModel.extractedDoc != nil && viewModel.viewMode == .pdf {
                floatingZoomCapsule
            }

            if viewModel.settings.showHiddenDiagnosticsHUD {
                StealthDiagnosticsHUD(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, 12)
                    .padding(.top, 60)
            }

            bottomControlSection
        }
    }

    @ViewBuilder
    private var readerContentArea: some View {
        if let doc = viewModel.extractedDoc, let pdf = viewModel.pdfDocument {
            ZStack {
                if viewModel.viewMode == .pdf {
                    PDFKitContainerView(
                        pdfDocument: pdf,
                        tokens: doc.tokens,
                        tokensByPage: doc.tokensByPage,
                        activeWordIndex: viewModel.uiSyncedWordIndex,
                        highlightColor: viewModel.settings.highlightColor.uiColor,
                        isTrackingActive: viewModel.isListening || viewModel.isSimulating,
                        autoScrollEnabled: viewModel.settings.autoScrollPDF,
                        autoScrollBehavior: viewModel.settings.autoScrollBehavior,
                        autoZoomBehavior: viewModel.settings.autoZoomBehavior,
                        autoScrollSmoothness: viewModel.settings.autoScrollSmoothness,
                        zoomCommand: zoomCommand,
                        spotlightFlashToken: viewModel.spotlightFlashToken,
                        bottomContentInset: dynamicReaderBottomInset,
                        onTapWordIndex: { index in
                            viewModel.jumpToWord(index: index)
                        },
                        onManualPageChanged: { index in
                            viewModel.jumpToWord(index: index, announce: false)
                        },
                        onZoomPercentChanged: { pct in
                            currentZoomPercent = pct
                        }
                    )
                    .transition(.opacity)
                } else {
                    FocusReaderView(
                        chunks: doc.isLargeDocument
                            ? doc.focusChunks(
                                inPageWindowAround: doc.tokens[safe: viewModel.uiSyncedWordIndex]?.pageIndex ?? 0,
                                radius: 6
                            )
                            : doc.focusChunks,
                        chunkIDForWord: { doc.chunkID(forWordIndex: $0) },
                        activeWordIndex: viewModel.uiSyncedWordIndex,
                        theme: viewModel.settings.theme,
                        highlightColor: viewModel.settings.highlightColor.swiftUIColor,
                        highlightStyle: viewModel.settings.highlightStyle,
                        fontDesign: viewModel.settings.focusFontDesign,
                        fontSize: viewModel.settings.focusFontSize,
                        lineSpacing: viewModel.settings.focusLineSpacing,
                        dimPastWords: viewModel.settings.dimPastWords,
                        spotlightFlashToken: viewModel.spotlightFlashToken,
                        bottomContentInset: dynamicReaderBottomInset,
                        onTapWord: { index in
                            viewModel.jumpToWord(index: index)
                        },
                        onLongPressWord: { token in
                            viewModel.openWordLookup(for: token)
                        }
                    )
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.22), value: viewModel.viewMode)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            emptyStateView
        }
    }

    private var floatingZoomCapsule: some View {
        VStack(spacing: 0) {
            if isZoomMenuExpanded {
                expandedZoomControls
            }

            Button {
                if viewModel.settings.hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                    isZoomMenuExpanded.toggle()
                }
            } label: {
                zoomTriggerLabel
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isZoomMenuExpanded ? "Yakınlaştırma menüsünü kapat" : "Yakınlaştırma menüsünü aç")
        }
        .foregroundStyle(.primary)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
        .animation(.spring(response: 0.34, dampingFraction: 0.78), value: isZoomMenuExpanded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 12)
        .padding(.bottom, viewModel.pendingFailedOCRPages.isEmpty ? 124 : 176)
        .animation(.easeInOut(duration: 0.2), value: viewModel.pendingFailedOCRPages.isEmpty)
        .onChange(of: viewModel.viewMode) { _, newMode in
            if newMode != .pdf && isZoomMenuExpanded {
                isZoomMenuExpanded = false
            }
        }
    }

    private var expandedZoomControls: some View {
        VStack(spacing: 0) {
            Button {
                sendZoomCommand(.zoomIn)
            } label: {
                Image(systemName: "plus.magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 40, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Yakınlaştır")

            Divider().frame(width: 24)

            Button {
                sendZoomCommand(.fitPage)
            } label: {
                Text("%\(currentZoomPercent)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(currentZoomPercent == 100 ? Color.secondary : Color.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 40, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Yakınlaştırma yüzde \(currentZoomPercent), sayfaya sığdırmak için dokun")

            Divider().frame(width: 24)

            Button {
                sendZoomCommand(.zoomOut)
            } label: {
                Image(systemName: "minus.magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 40, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Uzaklaştır")

            Divider().frame(width: 24)

            Button {
                sendZoomCommand(.focusActiveWord)
                viewModel.triggerReturnSpotlight()
            } label: {
                Image(systemName: "scope")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 40, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Aktif kelimeye odaklan")

            Divider().frame(width: 24)
        }
        .transition(
            .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.85, anchor: .bottom)),
                removal: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.85, anchor: .bottom))
            )
        )
    }

    @ViewBuilder
    private var zoomTriggerLabel: some View {
        if isZoomMenuExpanded {
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.secondary)
        } else if currentZoomPercent != 100 {
            Text("%\(currentZoomPercent)")
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        } else {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }

    private var bottomControlSection: some View {
        VStack(spacing: 8) {
            if let failedPage = viewModel.pendingFailedOCRPages.first {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "doc.viewfinder")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                            .padding(.top, 1)
                        Text("Bu sayfa taranmış görsel içeriyor, metin okunamadı.")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        Button {
                            viewModel.skipFailedOCRPage(failedPage)
                        } label: {
                            Text("Sonraki Sayfaya Geç")
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)

                        Button {
                            viewModel.showManualOCRPageSheet = true
                        } label: {
                            Text("Metni Elle Ekle")
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.30), lineWidth: 0.75)
                )
                .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
                .padding(.horizontal, 16)
            }

            ControlBarView {
                activeLocalSheet = .pageJump
            }
        }
    }

    @ViewBuilder
    private var leadingToolbarItems: some View {
        Button {
            viewModel.showLibrarySheet = true
        } label: {
            Image(systemName: "books.vertical")
                .font(.body.weight(.medium))
        }
        .accessibilityLabel("Kütüphane")
        .accessibilityIdentifier("libraryButton")

        Button {
            activeLocalSheet = .learningIntelligence
        } label: {
            Image(systemName: "brain.head.profile")
                .font(.body.weight(.medium))
        }
        .accessibilityLabel("Okuma Gelişimi")
        .accessibilityIdentifier("learningButton")
    }

    @ViewBuilder
    private var trailingToolbarItems: some View {
        Button {
            viewModel.togglePiPMiniCard()
        } label: {
            Image(systemName: viewModel.isPiPActive ? "pip.exit" : "pip.enter")
                .font(.body.weight(.medium))
        }
        .accessibilityLabel(viewModel.isPiPActive ? "Küçük Kartı Kapat" : "Küçük Kart")

        Menu {
            Section {
                Button {
                    showFileImporter = true
                } label: {
                    Label("PDF Ekle", systemImage: "doc.badge.plus")
                }
            }

            Section {
                Button {
                    activeLocalSheet = .menuHub
                } label: {
                    Label("Analiz ve Araçlar", systemImage: "square.grid.2x2")
                }

                Button {
                    activeLocalSheet = .pageJump
                } label: {
                    Label("Sayfaya Git", systemImage: "arrow.up.and.down.text.horizontal")
                }
                .disabled(viewModel.extractedDoc == nil)
            }

            Section {
                Button {
                    activeLocalSheet = .settings
                } label: {
                    Label("Ayarlar", systemImage: "gearshape")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.body.weight(.medium))
        }
        .accessibilityLabel("Menü")
        .accessibilityIdentifier("menuButton")
    }

    private var turnAlertBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.and.waves.left.and.right.fill")
                .font(.headline)
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("SIRA SENDE")
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.9))
                Text(viewModel.matchedTriggerWord ?? "Tetik kelime duyuldu")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("Tamam") {
                viewModel.dismissTurnAlert()
            }
            .font(.caption.weight(.bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.22), in: Capsule())
            .foregroundStyle(.white)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                colors: [Color.orange, Color(red: 0.90, green: 0.34, blue: 0.12)],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .shadow(color: Color.orange.opacity(0.35), radius: 10, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private func sendZoomCommand(_ action: PDFZoomCommand.Action) {
        zoomCommandSeq += 1
        zoomCommand = PDFZoomCommand(id: zoomCommandSeq, action: action)
        if viewModel.settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.14), radius: 8, y: 4)

            Text("Sesli PDF Takibine Hazır")
                .accessibilityIdentifier("emptyStateTitle")
                .font(.title3.bold())
                .foregroundStyle(viewModel.settings.theme.primaryTextColor)
                .multilineTextAlignment(.center)

            Text("Bir veya birden fazla PDF seçin. Ekran kilitliyken bile sesli okumanızı gerçek zamanlı takip eder.")
                .font(.subheadline)
                .foregroundStyle(viewModel.settings.theme.secondaryTextColor)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 32)

            VStack(spacing: 10) {
                Button {
                    showFileImporter = true
                } label: {
                    Label("PDF Dosyası Seç", systemImage: "folder.fill")
                        .accessibilityIdentifier("importPDFButton")
                        .font(.headline)
                        .frame(maxWidth: 260)
                        .padding(.vertical, 13)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                if !viewModel.libraryItems.isEmpty {
                    Button {
                        viewModel.showLibrarySheet = true
                    } label: {
                        Label("Kütüphaneden Seç (\(viewModel.libraryItems.count))", systemImage: "books.vertical")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: 260)
                            .padding(.vertical, 11)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
        .padding(.bottom, 96)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ManualOCRPageSheet: View {
    let pageNumber: Int
    let onSave: (String) -> Void
    let onSkip: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var manualText: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Sayfa \(pageNumber) Metni") {
                    TextEditor(text: $manualText)
                        .frame(minHeight: 160)
                }
            }
            .navigationTitle("Metni Elle Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Atla") {
                        onSkip()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ekle") {
                        onSave(manualText)
                        dismiss()
                    }
                    .disabled(manualText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
