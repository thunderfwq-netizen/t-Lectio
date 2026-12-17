import Foundation
import PDFKit
import UIKit

/// Kütüphane rafındaki PDF kitaplarının 1. sayfa kapak önizlemelerini bellek ve disk üzerinde önbellekler.
final class LibraryCoverCache {
    static let shared = LibraryCoverCache()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let renderQueue = DispatchQueue(label: "com.tlectio.covercache", qos: .userInitiated)
    private let cacheDirectory: URL
    private var memoryWarningObserver: NSObjectProtocol?

    private init() {
        memoryCache.countLimit = 80
        memoryCache.totalCostLimit = 30 * 1024 * 1024
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        cacheDirectory = caches.appendingPathComponent("PDFCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        var mutableCacheDir = cacheDirectory
        var rv = URLResourceValues()
        rv.isExcludedFromBackup = true
        try? mutableCacheDir.setResourceValues(rv)
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.memoryCache.removeAllObjects()
        }
    }

    deinit {
        if let obs = memoryWarningObserver {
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

            if let data = try? Data(contentsOf: diskURL), let diskImg = UIImage(data: data) {
                self.memoryCache.setObject(diskImg, forKey: documentID as NSString, cost: Self.imageMemoryCost(diskImg))
                DispatchQueue.main.async { completion(diskImg) }
                return
            }

            guard let doc = PDFDocument(url: pdfURL), let page = doc.page(at: 0) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            let thumb = page.thumbnail(of: targetSize, for: .cropBox)
            self.memoryCache.setObject(thumb, forKey: documentID as NSString, cost: Self.imageMemoryCost(thumb))
            if let jpeg = thumb.jpegData(compressionQuality: 0.78) {
                try? jpeg.write(to: diskURL, options: .atomic)
            }
            DispatchQueue.main.async { completion(thumb) }
        }
    }

    func removeCover(for documentID: String) {
        memoryCache.removeObject(forKey: documentID as NSString)
        let safeID = documentID.replacingOccurrences(of: "/", with: "_")
        let diskURL = cacheDirectory.appendingPathComponent("\(safeID).jpg")
        try? FileManager.default.removeItem(at: diskURL)
    }

    private static func imageMemoryCost(_ image: UIImage) -> Int {
        let w = Int(image.size.width * image.scale)
        let h = Int(image.size.height * image.scale)
        return max(1024, w * h * 4)
    }
}
