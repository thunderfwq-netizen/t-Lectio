import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum LibraryFilterTab: String, CaseIterable, Identifiable {
    case all = "Tümü"
    case inProgress = "Devam Edenler"
    case completed = "Tamamlananlar"

    var id: String { rawValue }
}

private enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case recent = "Son Açılan"
    case title = "Ada Göre"
    case progress = "İlerleme"

    var id: String { rawValue }
}

/// Açık ve koyu tema destekli, çoklu PDF yüklemeli ve kararlı animasyonlu PDF kütüphanesi.
struct LibrarySheet: View {
    @Environment(ReaderViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss


    @State private var searchText: String = ""
    @State private var selectedFilter: LibraryFilterTab = .all
    @State private var sortOrder: LibrarySortOrder = .recent
    @State private var itemPendingDelete: LibraryDocumentItem?
    @State private var showMultiPDFImporter: Bool = false
    @State private var importErrorMessage: String? = nil
    @Namespace private var libraryAnimNamespace

    private var libraryTheme: LibraryThemeMode {
        viewModel.settings.libraryTheme
    }

    private var isDark: Bool {
        libraryTheme == .dark
    }

    private var canvasBg: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.95, green: 0.96, blue: 0.98)
        case .dark:  return Color(red: 0.08, green: 0.10, blue: 0.14)
        case .sepia: return Color(red: 0.96, green: 0.93, blue: 0.87)
        }
    }

    private var surfaceBg: Color {
        switch libraryTheme {
        case .light: return Color.white
        case .dark:  return Color(red: 0.13, green: 0.16, blue: 0.22)
        case .sepia: return Color(red: 0.99, green: 0.97, blue: 0.93)
        }
    }

    private var cardBg: Color {
        switch libraryTheme {
        case .light: return Color.white
        case .dark:  return Color(red: 0.15, green: 0.19, blue: 0.26)
        case .sepia: return Color(red: 0.99, green: 0.97, blue: 0.93)
        }
    }

    private var heroGradientColors: [Color] {
        switch libraryTheme {
        case .light: return [Color.white, Color(red: 0.93, green: 0.95, blue: 0.99)]
        case .dark:  return [Color(red: 0.16, green: 0.22, blue: 0.31), Color(red: 0.12, green: 0.15, blue: 0.21)]
        case .sepia: return [Color(red: 0.99, green: 0.97, blue: 0.92), Color(red: 0.93, green: 0.88, blue: 0.80)]
        }
    }

    private var primaryInk: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.08, green: 0.11, blue: 0.17)
        case .dark:  return Color.white
        case .sepia: return Color(red: 0.22, green: 0.16, blue: 0.10)
        }
    }

    private var secondaryInk: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.34, green: 0.40, blue: 0.49)
        case .dark:  return Color.white.opacity(0.70)
        case .sepia: return Color(red: 0.44, green: 0.35, blue: 0.26)
        }
    }

    private var mutedInk: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.48, green: 0.53, blue: 0.62)
        case .dark:  return Color.white.opacity(0.48)
        case .sepia: return Color(red: 0.56, green: 0.47, blue: 0.37)
        }
    }

    private var hairlineStroke: Color {
        switch libraryTheme {
        case .light: return Color.black.opacity(0.08)
        case .dark:  return Color.white.opacity(0.12)
        case .sepia: return Color(red: 0.42, green: 0.31, blue: 0.20).opacity(0.15)
        }
    }

    private var accentBlue: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.10, green: 0.45, blue: 0.91)
        case .dark:  return Color(red: 0.25, green: 0.64, blue: 0.98)
        case .sepia: return Color(red: 0.62, green: 0.34, blue: 0.14)
        }
    }

    private var playGreen: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.11, green: 0.55, blue: 0.27)
        case .dark:  return Color(red: 0.20, green: 0.74, blue: 0.38)
        case .sepia: return Color(red: 0.20, green: 0.48, blue: 0.28)
        }
    }

    private var heroItem: LibraryDocumentItem? {
        if let activeID = viewModel.extractedDoc?.documentID,
           let active = viewModel.libraryItems.first(where: { $0.documentID == activeID }) {
            return active
        }
        return viewModel.libraryItems.first
    }

    private var filteredItems: [LibraryDocumentItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = viewModel.libraryItems.filter { item in
            let matchesQuery = query.isEmpty ||
                item.displayTitle.localizedCaseInsensitiveContains(query) ||
                item.fileName.localizedCaseInsensitiveContains(query)
            guard matchesQuery else { return false }
            switch selectedFilter {
            case .all:
                return true
            case .inProgress:
                return item.progressPercent < 98
            case .completed:
                return item.progressPercent >= 98
            }
        }

        switch sortOrder {
        case .recent:
            return base.sorted { $0.lastOpenedAt > $1.lastOpenedAt }
        case .title:
            return base.sorted { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
        case .progress:
            return base.sorted { $0.progressFraction > $1.progressFraction }
        }
    }

    private let gridColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                canvasBg.ignoresSafeArea()

                if viewModel.libraryItems.isEmpty && !viewModel.isImportingPDF {
                    emptyLibraryView
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if viewModel.isImportingPDF {
                                importingBanner
                            }

                            if let hero = heroItem, searchText.isEmpty, selectedFilter == .all {
                                heroContinueCard(hero)
                                    .transition(
                                        .asymmetric(
                                            insertion: .move(edge: .top).combined(with: .opacity),
                                            removal: .scale(scale: 0.96).combined(with: .opacity)
                                        )
                                    )
                            }

                            searchAndFilterBar

                            shelfHeader

                            if filteredItems.isEmpty {
                                VStack(spacing: 10) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.title2)
                                        .foregroundStyle(mutedInk)
                                    Text("Eşleşen PDF bulunamadı")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(secondaryInk)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 36)
                            } else {
                                LazyVGrid(columns: gridColumns, spacing: 16) {
                                    ForEach(filteredItems) { item in
                                        Button {
                                            triggerLightHaptic()
                                            openDocumentCleanly(item, fromStart: false)
                                        } label: {
                                            LibraryCoverTile(
                                                item: item,
                                                isCurrent: viewModel.extractedDoc?.documentID == item.documentID,
                                                libraryTheme: libraryTheme,
                                                accentColor: accentBlue,
                                                playGreen: playGreen,
                                                surfaceColor: cardBg,
                                                primaryInk: primaryInk,
                                                secondaryInk: secondaryInk,
                                                hairlineStroke: hairlineStroke
                                            )
                                        }
                                        .buttonStyle(LibrarySmartPressButtonStyle(pressedScale: 0.96))
                                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .contextMenu {
                                            Button {
                                                openDocumentCleanly(item, fromStart: false)
                                            } label: {
                                                Label("Kaldığın Yerden Aç", systemImage: "play.fill")
                                            }

                                            Button {
                                                openDocumentCleanly(item, fromStart: true)
                                            } label: {
                                                Label("Baştan Başla", systemImage: "arrow.counterclockwise")
                                            }

                                            Divider()

                                            Button(role: .destructive) {
                                                itemPendingDelete = item
                                            } label: {
                                                Label("Kütüphaneden Sil", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 28)
                        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: filteredItems.map(\.documentID))
                        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: selectedFilter)
                        .animation(.easeInOut(duration: 0.22), value: searchText.isEmpty)
                    }
                }
            }
            .navigationTitle("Kütüphane")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(isDark ? .dark : .light, for: .navigationBar)
            .toolbarBackground(surfaceBg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        dismiss()
                    }
                    .foregroundStyle(primaryInk)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showMultiPDFImporter = true
                    } label: {
                        Label("PDF Ekle", systemImage: "plus.circle.fill")
                            .foregroundStyle(accentBlue)
                    }
                    .disabled(viewModel.isImportingPDF)
                }
            }
            .fileImporter(
                isPresented: $showMultiPDFImporter,
                allowedContentTypes: [.pdf],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    guard !urls.isEmpty else { return }
                    if urls.count == 1 {
                        dismiss()
                        DispatchQueue.main.async {
                            viewModel.importPDFs(from: urls)
                        }
                    } else {
                        viewModel.importPDFs(from: urls)
                    }
                case .failure(let error):
                    importErrorMessage = "Dosya seçilemedi: \(error.localizedDescription)"
                }
            }
            .alert(
                "Dosya Seçilemedi",
                isPresented: Binding(
                    get: { importErrorMessage != nil },
                    set: { if !$0 { importErrorMessage = nil } }
                )
            ) {
                Button("Tamam", role: .cancel) {
                    importErrorMessage = nil
                }
            } message: {
                Text(importErrorMessage ?? "")
            }
            .alert(
                "PDF Kütüphaneden Silinsin mi?",
                isPresented: Binding(
                    get: { itemPendingDelete != nil },
                    set: { if !$0 { itemPendingDelete = nil } }
                ),
                presenting: itemPendingDelete
            ) { item in
                Button("Sil", role: .destructive) {
                    LibraryCoverCache.shared.removeCover(for: item.documentID)
                    viewModel.deleteLibraryDocument(item)
                    itemPendingDelete = nil
                }
                Button("Vazgeç", role: .cancel) {
                    itemPendingDelete = nil
                }
            } message: { item in
                Text("‘\(item.displayTitle)’ kütüphaneden ve cihaz kopyasından kaldırılacak.")
            }
        }
        .preferredColorScheme(isDark ? .dark : .light)
    }

    private func triggerLightHaptic() {
        if viewModel.settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func openDocumentCleanly(_ item: LibraryDocumentItem, fromStart: Bool) {
        dismiss()
        DispatchQueue.main.async {
            if fromStart {
                viewModel.openLibraryDocumentFromStart(item)
            } else {
                viewModel.openLibraryDocument(item)
            }
        }
    }

    private var importingBanner: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(accentBlue)
            Text(viewModel.statusBanner)
                .font(.caption.weight(.semibold))
                .foregroundStyle(primaryInk)
                .lineLimit(2)
            Spacer()
            Button("İptal") {
                viewModel.cancelPDFImport()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.red)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(surfaceBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(accentBlue.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Hero "Devam Et" Banner
    private func heroContinueCard(_ item: LibraryDocumentItem) -> some View {
        let isCurrent = (viewModel.extractedDoc?.documentID == item.documentID)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                PDFCoverImageView(item: item, cornerRadius: 10, libraryTheme: libraryTheme)
                    .frame(width: 82, height: 114)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(hairlineStroke, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(isDark ? 0.45 : 0.12), radius: 6, y: 3)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(isCurrent ? "ŞU AN AÇIK" : "SON OKUNAN")
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background((isCurrent ? playGreen : accentBlue).opacity(isDark ? 0.22 : 0.14))
                            .foregroundStyle(isCurrent ? playGreen : accentBlue)
                            .clipShape(Capsule())

                        Spacer()

                        Text("%\(item.progressPercent)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(primaryInk)
                    }

                    Text(item.displayTitle)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(primaryInk)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Label("Sayfa \(item.currentPageIndex + 1)/\(max(1, item.pageCount))", systemImage: "doc.plaintext")
                        if item.currentWordIndex > 0, !item.currentWordPreview.isEmpty {
                            Text("•")
                            Text("‘\(item.currentWordPreview)’")
                                .lineLimit(1)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(secondaryInk)

                    Spacer(minLength: 2)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accentBlue, playGreen],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geo.size.width * item.progressFraction))
                        }
                    }
                    .frame(height: 6)
                }
            }

            HStack(spacing: 10) {
                Button {
                    triggerLightHaptic()
                    openDocumentCleanly(item, fromStart: false)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text("OKUMAYA DEVAM ET")
                            .font(.subheadline.weight(.bold))
                            .tracking(0.4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(playGreen)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(LibrarySmartPressButtonStyle(pressedScale: 0.96))

                Button {
                    triggerLightHaptic()
                    openDocumentCleanly(item, fromStart: true)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
                        .foregroundStyle(primaryInk)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(LibrarySmartPressButtonStyle(pressedScale: 0.92))
                .accessibilityLabel("Baştan Başla")
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: heroGradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(hairlineStroke, lineWidth: 1)
        )
        .shadow(color: .black.opacity(isDark ? 0.28 : 0.06), radius: 8, y: 3)
    }

    // MARK: - Arama, Filtre ve Sıralama Çubuğu
    private var searchAndFilterBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(mutedInk)
                TextField("Kütüphanede PDF ara...", text: $searchText)
                    .foregroundStyle(primaryInk)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        triggerLightHaptic()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            searchText = ""
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(mutedInk)
                    }
                    .buttonStyle(LibrarySmartPressButtonStyle(pressedScale: 0.86))
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(surfaceBg)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(hairlineStroke, lineWidth: 1)
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LibraryFilterTab.allCases) { tab in
                        let isSelected = (selectedFilter == tab)
                        Button {
                            guard selectedFilter != tab else { return }
                            triggerLightHaptic()
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                selectedFilter = tab
                            }
                        } label: {
                            Text(tab.rawValue)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(accentBlue)
                                            .matchedGeometryEffect(id: "activeLibraryFilterPill", in: libraryAnimNamespace)
                                    } else {
                                        Capsule()
                                            .fill(surfaceBg)
                                    }
                                }
                                .foregroundStyle(isSelected ? .white : secondaryInk)
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? Color.clear : hairlineStroke, lineWidth: 1)
                                )
                        }
                        .buttonStyle(LibrarySmartPressButtonStyle(pressedScale: 0.94))
                    }
                }
            }
        }
    }

    private var shelfHeader: some View {
        HStack(spacing: 8) {
            Text("KİTAPLIĞIN")
                .font(.caption.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(secondaryInk)
            Text("(\(filteredItems.count))")
                .font(.caption.weight(.bold))
                .foregroundStyle(accentBlue)
            Spacer(minLength: 4)
            Menu {
                ForEach(LibrarySortOrder.allCases) { order in
                    Button {
                        triggerLightHaptic()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                            sortOrder = order
                        }
                    } label: {
                        HStack {
                            Text(order.rawValue)
                            if sortOrder == order {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(sortOrder.rawValue)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(primaryInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(surfaceBg)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(hairlineStroke, lineWidth: 1)
                )
            }
        }
    }

    private var emptyLibraryView: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 50))
                .foregroundStyle(accentBlue)

            Text("Kütüphaneniz Boş")
                .font(.title3.bold())
                .foregroundStyle(primaryInk)

            Text("Tekli veya birden fazla PDF seçerek kütüphanenize ekleyebilir, kaldığınız sayfa ve kelimeden dilediğiniz zaman devam edebilirsiniz.")
                .font(.subheadline)
                .foregroundStyle(secondaryInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Button {
                showMultiPDFImporter = true
            } label: {
                Label("PDF Ekle (Çoklu Seçim)", systemImage: "folder.badge.plus")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(playGreen)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Kütüphane Kapak Kartı (2:3 Dikey Raf Kartı)
private struct LibraryCoverTile: View {
    let item: LibraryDocumentItem
    let isCurrent: Bool
    let libraryTheme: LibraryThemeMode
    let accentColor: Color
    private var isDark: Bool { libraryTheme == .dark }
    let playGreen: Color
    let surfaceColor: Color
    let primaryInk: Color
    let secondaryInk: Color
    let hairlineStroke: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                PDFCoverImageView(item: item, cornerRadius: 0, libraryTheme: libraryTheme)
                    .frame(height: 184)
                    .frame(maxWidth: .infinity)
                    .clipped()

                LinearGradient(
                    colors: [.clear, Color.black.opacity(isDark ? 0.65 : 0.28)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                HStack(spacing: 4) {
                    if isCurrent {
                        Circle()
                            .fill(playGreen)
                            .frame(width: 7, height: 7)
                        Text("AÇIK")
                            .font(.system(size: 9, weight: .bold))
                    } else {
                        Text("%\(item.progressPercent)")
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.68))
                .clipShape(Capsule())
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(item.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(primaryInk)
                    .lineLimit(2)
                    .frame(minHeight: 36, alignment: .topLeading)

                HStack(spacing: 4) {
                    Text("S. \(item.currentPageIndex + 1)/\(max(1, item.pageCount))")
                    if !item.currentWordPreview.isEmpty && item.currentWordIndex > 0 {
                        Text("•")
                        Text(item.currentWordPreview)
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(secondaryInk)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08))
                        Capsule()
                            .fill(isCurrent ? playGreen : accentColor)
                            .frame(width: max(4, geo.size.width * item.progressFraction))
                    }
                }
                .frame(height: 4)
            }
            .padding(10)
            .background(surfaceColor)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isCurrent ? playGreen : hairlineStroke, lineWidth: isCurrent ? 2 : 1)
        )
        .shadow(color: .black.opacity(isDark ? 0.30 : 0.08), radius: 6, y: 3)
    }
}

// MARK: - PDF 1. Sayfa Kapak Görünümü
private struct PDFCoverImageView: View {
    let item: LibraryDocumentItem
    let cornerRadius: CGFloat
    let libraryTheme: LibraryThemeMode

    @State private var coverImage: UIImage?

    private var placeholderColors: [Color] {
        switch libraryTheme {
        case .light: return [Color(red: 0.88, green: 0.91, blue: 0.96), Color(red: 0.82, green: 0.86, blue: 0.93)]
        case .dark:  return [Color(red: 0.18, green: 0.25, blue: 0.36), Color(red: 0.11, green: 0.15, blue: 0.22)]
        case .sepia: return [Color(red: 0.92, green: 0.86, blue: 0.77), Color(red: 0.85, green: 0.78, blue: 0.67)]
        }
    }

    private var placeholderIconColor: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.24, green: 0.36, blue: 0.56).opacity(0.65)
        case .dark:  return .white.opacity(0.45)
        case .sepia: return Color(red: 0.48, green: 0.33, blue: 0.19).opacity(0.65)
        }
    }

    private var placeholderTextColor: Color {
        switch libraryTheme {
        case .light: return Color(red: 0.18, green: 0.24, blue: 0.34)
        case .dark:  return .white.opacity(0.65)
        case .sepia: return Color(red: 0.28, green: 0.20, blue: 0.12)
        }
    }

    var body: some View {
        Group {
            if let img = coverImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: placeholderColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    VStack(spacing: 6) {
                        Image(systemName: "doc.richtext.fill")
                            .font(.title)
                            .foregroundStyle(placeholderIconColor)
                        Text(item.displayTitle)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(placeholderTextColor)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .padding(.horizontal, 8)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .onAppear {
            if let cached = LibraryCoverCache.shared.cachedCover(for: item.documentID) {
                coverImage = cached
            } else {
                LibraryCoverCache.shared.loadCover(documentID: item.documentID, pdfURL: item.resolvedURL) { img in
                    coverImage = img
                }
            }
        }
    }
}

// MARK: - Akıllı Dokunma & Yaylı Geri Bildirim Düğme Stili
private struct LibrarySmartPressButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}
