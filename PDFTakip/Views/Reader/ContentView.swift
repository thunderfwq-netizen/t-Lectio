import SwiftUI
import Combine
import UIKit
import UniformTypeIdentifiers

/// +400 sayfa veya 89.000+ kelimelik yoğun PDF’lerde, termal yükselmede, Düşük Güç Modu’nda
/// veya Saydamlığı Azalt açıkken canlı GPU blur (`.ultraThinMaterial`) yerine tema uyumlu
/// düz kapsül arka planına geçiş kararını üretir.
enum AdaptiveChromePolicy {
    /// 406 sayfalık gerçek roman PDF’i taraması (90.642 kelime, 223,26 kelime/sayfa → 400 sayfa ≈ 89.302 kelime)
    /// referans alınarak belirlenen düz arka plan geçiş eşikleri.
    static let flatChromePageThreshold: Int = 400
    static let flatChromeTokenThreshold: Int = 89_000

    nonisolated static func isHeavyPDFForFlatChrome(pageCount: Int, tokenCount: Int) -> Bool {
        pageCount >= flatChromePageThreshold || tokenCount >= flatChromeTokenThreshold
    }

    nonisolated static func shouldUseFlatChrome(
        thermalState: ProcessInfo.ThermalState,
        isLowPowerMode: Bool,
        reduceTransparency: Bool,
        isHeavyPDF: Bool
    ) -> Bool {
        thermalState != .nominal || isLowPowerMode || reduceTransparency || isHeavyPDF
    }

    static func flatChromeFill(for theme: ReaderTheme) -> Color {
        switch theme {
        case .light:
            return Color(uiColor: .secondarySystemBackground).opacity(0.95)
        case .dark:
            return Color(red: 0.13, green: 0.14, blue: 0.17).opacity(0.95)
        case .sepia:
            return Color(red: 0.94, green: 0.90, blue: 0.82).opacity(0.96)
        }
    }
}

struct ContentView: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
    @State private var showPageSidebar: Bool = false
    @State private var currentThermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    @State private var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var useFlatChrome: Bool {
        let isHeavyPDF = viewModel.extractedDoc.map {
            AdaptiveChromePolicy.isHeavyPDFForFlatChrome(
                pageCount: $0.pageCount,
                tokenCount: $0.tokens.count
            )
        } ?? false
        return AdaptiveChromePolicy.shouldUseFlatChrome(
            thermalState: currentThermalState,
            isLowPowerMode: isLowPowerMode,
            reduceTransparency: reduceTransparency,
            isHeavyPDF: isHeavyPDF
        )
    }

    private var flatChromeFill: Color {
        AdaptiveChromePolicy.flatChromeFill(for: viewModel.settings.theme)
    }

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
                .onChange(of: viewModel.viewMode) { _, newMode in
                    if newMode != .pdf && showPageSidebar {
                        showPageSidebar = false
                    }
                    viewModel.syncCurrentWordForModeSwitch()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        currentThermalState = ProcessInfo.processInfo.thermalState
                        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
                    }
                    viewModel.handleScenePhaseChange(newPhase)
                }
                .onReceive(
                    NotificationCenter.default
                        .publisher(for: ProcessInfo.thermalStateDidChangeNotification)
                        .receive(on: RunLoop.main)
                ) { _ in
                    currentThermalState = ProcessInfo.processInfo.thermalState
                }
                .onReceive(
                    NotificationCenter.default
                        .publisher(for: .NSProcessInfoPowerStateDidChange)
                        .receive(on: RunLoop.main)
                ) { _ in
                    isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
                }
                .overlay(alignment: .top) {
                    if viewModel.isNameAlertActive {
                        turnAlertBanner
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.82), value: viewModel.isNameAlertActive)
        }
    }

    private var mainStageView: some View {
        ZStack(alignment: .bottom) {
            readerContentArea

            if let doc = viewModel.extractedDoc, let pdf = viewModel.pdfDocument, viewModel.viewMode == .pdf {
                if !showPageSidebar {
                    Button {
                        if viewModel.settings.hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.84)) {
                            showPageSidebar = true
                        }
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .background(
                                useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
                                in: Circle()
                            )
                            .overlay(Circle().strokeBorder(Color.primary.opacity(useFlatChrome ? 0.18 : 0.14), lineWidth: 0.7))
                            .shadow(color: .black.opacity(useFlatChrome ? 0.10 : 0.16), radius: useFlatChrome ? 3 : 6, y: useFlatChrome ? 1 : 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("pageThumbnailSidebarButton")
                    .accessibilityLabel("Sayfa önizleme şeridini aç")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, 12)
                    .padding(.top, 12)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }

                if showPageSidebar {
                    HStack(spacing: 0) {
                        PDFPageThumbnailSidebarView(
                            pdfDocument: pdf,
                            documentID: doc.documentID,
                            pageCount: doc.pageCount,
                            currentPageIndex: viewModel.activeToken?.pageIndex ?? 0,
                            useFlatChrome: useFlatChrome,
                            flatChromeFill: flatChromeFill,
                            onSelectPage: { pageIdx in
                                if viewModel.settings.hapticsEnabled {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                }
                                if let firstTok = doc.tokensByPage[pageIdx]?.first {
                                    viewModel.jumpToWord(index: firstTok.index, announce: true)
                                } else if let fallbackTok = doc.tokens.first(where: { $0.pageIndex >= pageIdx }) ?? doc.tokens.last {
                                    viewModel.jumpToWord(index: fallbackTok.index, announce: true)
                                }
                            },
                            onOpenPageSearch: {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                    showPageSidebar = false
                                }
                                activeLocalSheet = .pageJump
                            },
                            onClose: {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                    showPageSidebar = false
                                }
                            }
                        )

                        Color.black.opacity(0.001)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                                    showPageSidebar = false
                                }
                            }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                    .zIndex(5)
                }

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
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: viewModel.viewMode)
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
                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78)) {
                    isZoomMenuExpanded.toggle()
                }
            } label: {
                zoomTriggerLabel
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isZoomMenuExpanded ? "Yakınlaştırma menüsünü kapat" : "Yakınlaştırma menüsünü aç")
        }
        .foregroundStyle(.primary)
        .background(
            useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(useFlatChrome ? 0.14 : 0.10), lineWidth: useFlatChrome ? 0.6 : 0.5)
        )
        .shadow(color: .black.opacity(useFlatChrome ? 0.08 : 0.10), radius: useFlatChrome ? 4 : 10, y: useFlatChrome ? 2 : 4)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78), value: isZoomMenuExpanded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 12)
        .padding(.bottom, viewModel.pendingFailedOCRPages.isEmpty ? 124 : 176)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: viewModel.pendingFailedOCRPages.isEmpty)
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
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Yakınlaştır")

            Divider().frame(width: 24)

            Button {
                sendZoomCommand(.fitPage)
            } label: {
                Text("%\(currentZoomPercent)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(currentZoomPercent == 100 ? Color.secondary : Color.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 44, height: 44)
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
                    .frame(width: 44, height: 44)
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
                    .frame(width: 44, height: 44)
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
                .font(.caption.weight(.bold).monospacedDigit())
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
                HStack(spacing: 10) {
                    Text("Sayfa \(failedPage + 1) OCR okuyamadı")
                        .font(.caption.weight(.semibold))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("Atla") {
                        viewModel.skipFailedOCRPage(failedPage)
                    }
                    .font(.caption.weight(.semibold))
                    Button("Metin Gir") {
                        viewModel.showManualOCRPageSheet = true
                    }
                    .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(useFlatChrome ? 0.14 : 0.08), lineWidth: useFlatChrome ? 0.6 : 0.5)
                )
                .padding(.horizontal, 16)
            }

            ControlBarView(
                useFlatChrome: useFlatChrome,
                flatChromeFill: flatChromeFill
            ) {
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
        .accessibilityLabel("t'Lectio Intelligence")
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
                .accessibilityIdentifier("settingsMenuItem")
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

            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                Text("Apple Cihaz İçi ile Anında Başla · API Anahtarı Gerekmez")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(viewModel.settings.theme.secondaryTextColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.06), in: Capsule())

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
                Section("Sayfa \(pageNumber) için Manuel Metin") {
                    TextEditor(text: $manualText)
                        .frame(minHeight: 160)
                }
            }
            .navigationTitle("OCR Başarısız Sayfa")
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
