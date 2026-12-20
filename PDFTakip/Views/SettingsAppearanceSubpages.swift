import SwiftUI
import UIKit

// MARK: - Kategori 1: Görünüm, Tema ve Özelleştirme
struct AppearanceAndThemeSettingsSubpage: View {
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

// MARK: - Alt Sayfa 1: Odak Modu ve Tipografi
struct FocusTypographySettingsSubpage: View {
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
struct PiPAppearanceSettingsSubpage: View {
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

// MARK: - Stüdyo Kalitesinde Görsel Tema Önizleme Kartları
struct ReaderThemePreviewCard: View {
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

struct LibraryThemePreviewCard: View {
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
