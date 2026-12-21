import SwiftUI
import UIKit
@preconcurrency import PDFKit

/// iOS Dosyalar (Files) tarzı açılır-kapanır sol kenar PDF sayfa önizleme şeridi.
/// Mevcut `PageJumpSheet`, `PDFKitContainerView` ve sesli takip sistemini bozmadan
/// görsel sayfa geçişi sunar; küçük resimler arka planda önbellekli olarak üretilir.
struct PDFPageThumbnailSidebarView: View {
    let pdfDocument: PDFDocument
    let documentID: String
    let pageCount: Int
    let currentPageIndex: Int
    let onSelectPage: (Int) -> Void
    let onOpenPageSearch: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Üst bar: Satır 1 (Arama + Kapat), Satır 2 (Tek satır sayfa sayacı)
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Button {
                        onOpenPageSearch()
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 30, height: 30)
                            .background(Color.primary.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Sayfa ve kelime ara")

                    Spacer(minLength: 4)

                    Button {
                        onClose()
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 30, height: 30)
                            .background(Color.accentColor.opacity(0.16), in: Circle())
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Sayfa şeridini kapat")
                }

                Text("\(currentPageIndex + 1) / \(max(1, pageCount))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background(Color.primary.opacity(0.06), in: Capsule())
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Divider().opacity(0.35)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 14) {
                        ForEach(0..<max(0, pageCount), id: \.self) { pageIdx in
                            PDFPageThumbnailCell(
                                pdfDocument: pdfDocument,
                                documentID: documentID,
                                pageIndex: pageIdx,
                                isSelected: pageIdx == currentPageIndex
                            )
                            .id(pageIdx)
                            .onTapGesture {
                                onSelectPage(pageIdx)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 12)
                    .padding(.bottom, 108)
                }
                .onAppear {
                    proxy.scrollTo(currentPageIndex, anchor: .center)
                }
                .onChange(of: currentPageIndex) { _, newIdx in
                    withAnimation(.easeInOut(duration: 0.22)) {
                        proxy.scrollTo(newIdx, anchor: .center)
                    }
                }
            }
        }
        .frame(width: 124)
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial, ignoresSafeAreaEdges: [])
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 0.6)
        }
        .clipped()
        .shadow(color: .black.opacity(0.18), radius: 12, x: 4, y: 0)
    }
}

private struct PDFPageThumbnailCell: View {
    let pdfDocument: PDFDocument
    let documentID: String
    let pageIndex: Int
    let isSelected: Bool

    @State private var thumbnail: UIImage?

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(.systemBackground))

                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                } else {
                    ProgressView()
                        .scaleEffect(0.7)
                }
            }
            .frame(width: 96, height: 132)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor : Color.primary.opacity(0.14),
                        lineWidth: isSelected ? 2.5 : 0.7
                    )
            )
            .shadow(
                color: isSelected ? Color.accentColor.opacity(0.28) : Color.black.opacity(0.12),
                radius: isSelected ? 6 : 3,
                y: 2
            )

            Text("\(pageIndex + 1)")
                .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(isSelected ? .white : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(isSelected ? Color.accentColor : Color.primary.opacity(0.08))
                )
        }
        .contentShape(Rectangle())
        .task(id: "\(documentID)-\(pageIndex)") {
            thumbnail = await PDFPageThumbnailCache.shared.thumbnail(
                for: pdfDocument,
                documentID: documentID,
                pageIndex: pageIndex
            )
        }
    }
}

/// Küçük sayfa önizlemelerini bellek dostu sınırlı NSCache içinde tutan arka plan üreticisi.
private final class PDFPageThumbnailCache: @unchecked Sendable {
    static let shared = PDFPageThumbnailCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 80
        return c
    }()

    func thumbnail(for pdfDocument: PDFDocument, documentID: String, pageIndex: Int) async -> UIImage? {
        let key = "\(documentID)_\(pageIndex)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        return await Task.detached(priority: .userInitiated) { [cache] () -> UIImage? in
            guard let page = pdfDocument.page(at: pageIndex) else { return nil }
            let image = page.thumbnail(of: CGSize(width: 192, height: 264), for: .mediaBox)
            cache.setObject(image, forKey: key)
            return image
        }.value
    }
}
