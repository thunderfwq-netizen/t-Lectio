import os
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
    var useFlatChrome: Bool = false
    var flatChromeFill: Color = Color(uiColor: .secondarySystemBackground).opacity(0.95)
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
        .background(
            useFlatChrome ? AnyShapeStyle(flatChromeFill) : AnyShapeStyle(.ultraThinMaterial),
            ignoresSafeAreaEdges: []
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 0.6)
        }
        .clipped()
        .shadow(color: .black.opacity(useFlatChrome ? 0.10 : 0.18), radius: useFlatChrome ? 4 : 12, x: useFlatChrome ? 2 : 4, y: 0)
    }
}

private struct PDFPageThumbnailCell: View {
    let pdfDocument: PDFDocument
    let documentID: String
    let pageIndex: Int
    let isSelected: Bool

    @Environment(\.displayScale) private var displayScale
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
            let rendered = await PDFPageThumbnailCache.shared.thumbnail(
                for: pdfDocument,
                documentID: documentID,
                pageIndex: pageIndex,
                displayScale: displayScale
            )
            guard !Task.isCancelled else { return }
            thumbnail = rendered
        }
    }
}

/// Atomik iptal ve tek-seferlik continuation kapısı: Swift @Sendable uyumlu,
/// iptal/tamamlanma yarışında çift-resume veya sızıntıyı matematiksel olarak imkansız kılar.
private final class ThumbnailTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<UIImage?, Never>?
    private var isCancelledFlag = false
    private var didResume = false
    let operation = BlockOperation()

    /// Continuation bağlanır; öncesinde iptal geldiyse anında nil ile döner ve false döndürür.
    func attach(_ continuation: CheckedContinuation<UIImage?, Never>) -> Bool {
        lock.lock()
        if isCancelledFlag {
            didResume = true
            lock.unlock()
            continuation.resume(returning: nil)
            return false
        }
        self.continuation = continuation
        lock.unlock()
        return true
    }

    func cancel() {
        operation.cancel()
        lock.lock()
        isCancelledFlag = true
        let cont = didResume ? nil : continuation
        didResume = true
        continuation = nil
        lock.unlock()
        cont?.resume(returning: nil)
    }

    func resumeOnce(with image: UIImage?) {
        lock.lock()
        let cont = didResume ? nil : continuation
        didResume = true
        continuation = nil
        lock.unlock()
        cont?.resume(returning: image)
    }
}

/// Küçük sayfa önizlemelerini seri render kuyruğu, 8-bit sRGB (.standard), gerçek bayt sınırı (24 MB),
/// görev iptali ve bellek baskısı temizliğiyle yöneten sıfır-sızıntılı önbellek.
private final class PDFPageThumbnailCache: @unchecked Sendable {
    static let shared = PDFPageThumbnailCache()

    private let cache: NSCache<NSString, UIImage>
    private let renderQueue: OperationQueue
    private let pressureSource: DispatchSourceMemoryPressure
    private var memoryWarningObserver: NSObjectProtocol?
    private var backgroundObserver: NSObjectProtocol?

    private static let minimumSafeHeadroomBytes: Int = 60 * 1024 * 1024
    private static let targetPointSize = CGSize(width: 96, height: 132)

    private init() {
        let c = NSCache<NSString, UIImage>()
        c.name = "com.tlectio.pdfSidebarThumbnails"
        c.countLimit = 80
        c.totalCostLimit = 24 * 1024 * 1024
        self.cache = c

        let queue = OperationQueue()
        queue.name = "com.tlectio.pdfSidebarThumbnails.serial"
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility
        self.renderQueue = queue

        let pressure = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        pressure.setEventHandler { [weak c] in
            c?.removeAllObjects()
        }
        pressure.resume()
        self.pressureSource = pressure

        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak c] _ in
            c?.removeAllObjects()
        }

        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak c] _ in
            c?.removeAllObjects()
        }
    }

    deinit {
        renderQueue.cancelAllOperations()
        pressureSource.cancel()
        if let obs = memoryWarningObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = backgroundObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    func thumbnail(
        for pdfDocument: PDFDocument,
        documentID: String,
        pageIndex: Int,
        displayScale: CGFloat
    ) async -> UIImage? {
        let key = "\(documentID)_\(pageIndex)_\(displayScale)"
        if let cached = cache.object(forKey: key as NSString) {
            return cached
        }
        if Task.isCancelled { return nil }

        // Yeni PDFDocument render kuyruğunda açılır; UI nesnesi iş parçacıkları arasında taşınmaz.
        guard let documentURL = pdfDocument.documentURL else { return nil }
        let safeScale = min(max(displayScale, 1.0), 2.0)
        let box = ThumbnailTaskBox()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard box.attach(continuation) else { return }

                box.operation.addExecutionBlock { [weak self, weak box] in
                    guard let self, let box, !box.operation.isCancelled else {
                        box?.resumeOnce(with: nil)
                        return
                    }
                    if let cached = self.cache.object(forKey: key as NSString) {
                        box.resumeOnce(with: cached)
                        return
                    }
                    let rendered: UIImage? = autoreleasepool {
                        guard !box.operation.isCancelled, let document = PDFDocument(url: documentURL), let page = document.page(at: pageIndex) else {
                            return nil
                        }
                        return Self.renderStandardRGBThumbnail(
                            page: page,
                            targetPointSize: Self.targetPointSize,
                            scale: safeScale
                        )
                    }
                    guard !box.operation.isCancelled else {
                        box.resumeOnce(with: nil)
                        return
                    }
                    if let rendered, Self.hasMemoryHeadroomForCaching() {
                        self.cache.setObject(rendered, forKey: key as NSString, cost: Self.imageMemoryCost(rendered))
                    }
                    box.resumeOnce(with: rendered)
                }

                self.renderQueue.addOperation(box.operation)
            }
        } onCancel: {
            box.cancel()
        }
    }

    private static func hasMemoryHeadroomForCaching() -> Bool {
        let available = os_proc_available_memory()
        return available == 0 || Int(available) >= minimumSafeHeadroomBytes
    }

    /// 0°/90°/180°/270° döndürülmüş sayfaları 8-bit sRGB (.standard) ve opak kağıt zeminle çizer.
    private static func renderStandardRGBThumbnail(
        page: PDFPage,
        targetPointSize: CGSize,
        scale: CGFloat
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.preferredRange = .standard
        format.opaque = true
        format.scale = min(max(scale, 1.0), 2.0)

        return UIGraphicsImageRenderer(size: targetPointSize, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: targetPointSize))

            let rawBounds = page.bounds(for: .mediaBox)
            let rotationTransform = page.transform(for: .mediaBox)
            let rotatedRect = rawBounds.applying(rotationTransform)
            let drawW = abs(rotatedRect.width)
            let drawH = abs(rotatedRect.height)
            guard drawW > 0, drawH > 0 else { return }

            let fit = min(targetPointSize.width / drawW, targetPointSize.height / drawH)
            let scaledW = drawW * fit
            let scaledH = drawH * fit
            let offsetX = (targetPointSize.width - scaledW) * 0.5
            let offsetY = (targetPointSize.height - scaledH) * 0.5

            let cg = ctx.cgContext
            cg.saveGState()
            cg.translateBy(x: offsetX, y: offsetY + scaledH)
            cg.scaleBy(x: fit, y: -fit)
            cg.translateBy(x: -rotatedRect.minX, y: -rotatedRect.minY)
            cg.concatenate(rotationTransform)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }

    private static func imageMemoryCost(_ image: UIImage) -> Int {
        if let cg = image.cgImage {
            return max(1024, cg.bytesPerRow * cg.height)
        }
        let w = Int(image.size.width * image.scale)
        let h = Int(image.size.height * image.scale)
        return max(1024, w * h * 4)
    }
}
