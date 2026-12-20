import SwiftUI
import UIKit
@preconcurrency import PDFKit

// MARK: - Kütüphane Kapak Kartı (2:3 Dikey Raf Kartı)
struct LibraryCoverTile: View {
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
struct PDFCoverImageView: View {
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
struct LibrarySmartPressButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}
