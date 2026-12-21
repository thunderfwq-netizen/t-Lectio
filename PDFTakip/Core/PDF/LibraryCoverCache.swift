import Foundation
import ImageIO
import os
import PDFKit
import UIKit

/// Kütüphane rafındaki PDF kitaplarının 1. sayfa kapak önizlemelerini bellek ve disk üzerinde önbellekler.
/// 8-bit sRGB (.standard), ImageIO downsampling, gerçek bayt maliyeti ve bellek baskısı temizliği kullanır.
final class LibraryCoverCache {
    static let shared = LibraryCoverCache()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let renderQueue = DispatchQueue(label: "com.tlectio.covercache", qos: .userInitiated)
    private let cacheDirectory: URL
    private let pressureSource: DispatchSourceMemoryPressure
    private var memoryWarningObserver: NSObjectProtocol?
    private var backgroundObserver: NSObjectProtocol?

    private static let minimumSafeHeadroomBytes: Int = 60 * 1024 * 1024

    private init() {
        memoryCache.name = "com.tlectio.libraryCoverCache"
        memoryCache.countLimit = 80
        memoryCache.totalCostLimit = 24 * 1024 * 1024
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        cacheDirectory = caches.appendingPathComponent("PDFCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        var mutableCacheDir = cacheDirectory
        var rv = URLResourceValues()
        rv.isExcludedFromBackup = true
        try? mutableCacheDir.setResourceValues(rv)

        pressureSource = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        pressureSource.setEventHandler { [weak self] in
            self?.memoryCache.removeAllObjects()
        }
        pressureSource.resume()

        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.memoryCache.removeAllObjects()
        }

        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.memoryCache.removeAllObjects()
        }
    }

    deinit {
        pressureSource.cancel()
        if let obs = memoryWarningObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = backgroundObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    func cachedCover(for documentID: String) -> UIImage? {
        memoryCache.object(forKey: documentID as NSString)
    }

    func loadCover(
        documentID: String,
        pdfURL: URL,
        targetSize: CGSize = CGSize(width: 280, height: 390),
        completion: @escaping (UIImage?) -> Void
    ) {
        if let mem = memoryCache.object(forKey: documentID as NSString) {
            completion(mem)
            return
        }

        let safeID = documentID.replacingOccurrences(of: "/", with: "_")
        let diskURL = cacheDirectory.appendingPathComponent("\(safeID).jpg")

        renderQueue.async { [weak self] in
            guard let self else { return }

            let loadedImage: UIImage? = autoreleasepool {
                if let diskImg = Self.downsampleDiskCover(at: diskURL, targetPointSize: targetSize, scale: 2.0) {
                    return diskImg
                }

                guard let doc = PDFDocument(url: pdfURL), let page = doc.page(at: 0) else {
                    return nil
                }

                let thumb = Self.renderStandardRGBPage(page: page, box: .cropBox, targetPointSize: targetSize, scale: 2.0)
                if let jpeg = thumb.jpegData(compressionQuality: 0.78) {
                    try? jpeg.write(to: diskURL, options: .atomic)
                }
                return thumb
            }

            if let loadedImage, Self.hasMemoryHeadroomForCaching() {
                self.memoryCache.setObject(
                    loadedImage,
                    forKey: documentID as NSString,
                    cost: Self.imageMemoryCost(loadedImage)
                )
            }
            DispatchQueue.main.async { completion(loadedImage) }
        }
    }

    func removeCover(for documentID: String) {
        memoryCache.removeObject(forKey: documentID as NSString)
        let safeID = documentID.replacingOccurrences(of: "/", with: "_")
        let diskURL = cacheDirectory.appendingPathComponent("\(safeID).jpg")
        try? FileManager.default.removeItem(at: diskURL)
    }

    private static func hasMemoryHeadroomForCaching() -> Bool {
        let available = os_proc_available_memory()
        // Simülatör / Mac Catalyst'te 0 döner; yalnızca gerçek iOS cihazda kritik eşikte durdur
        return available == 0 || Int(available) >= minimumSafeHeadroomBytes
    }

    private static func downsampleDiskCover(at url: URL, targetPointSize: CGSize, scale: CGFloat) -> UIImage? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let sourceOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOpts as CFDictionary) else {
            return nil
        }
        let maxPixel = max(targetPointSize.width, targetPointSize.height) * min(scale, 2.0)
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOpts as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }

    /// 0°/90°/180°/270° döndürülmüş PDF sayfalarını 8-bit sRGB (.standard) ve opak kağıt zeminle çizer.
    private static func renderStandardRGBPage(
        page: PDFPage,
        box: PDFDisplayBox,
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

            let rawBounds = page.bounds(for: box)
            let rotationTransform = page.transform(for: box)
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
            page.draw(with: box, to: cg)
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
