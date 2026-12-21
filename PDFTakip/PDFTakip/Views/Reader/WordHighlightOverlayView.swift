import UIKit
@preconcurrency import PDFKit

/// PDFPage döşemelerini (CATiledLayer) geçersiz kılmadan canlı kelime vurgusunu ve spot çerçevesini
/// doğrudan GPU destekli CALayer üzerinde çizen hafif üst katman.
final class WordHighlightOverlayView: UIView {
    private weak var page: PDFPage?
    private weak var pdfView: PDFView?

    private let spotlightLineLayer = CALayer()
    private let highlightLayer = CALayer()
    private let spotlightRingLayer = CALayer()

    private var currentHighlightPageBounds: CGRect?
    private var currentHighlightColor: UIColor?
    private var currentSpotlightLinePageBounds: CGRect?
    private var currentSpotlightTokenPageBounds: CGRect?
    private var currentSpotlightColor: UIColor?

    init(page: PDFPage, pdfView: PDFView) {
        self.page = page
        self.pdfView = pdfView
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = false

        spotlightLineLayer.isHidden = true
        spotlightLineLayer.cornerRadius = 4.0
        layer.addSublayer(spotlightLineLayer)

        highlightLayer.isHidden = true
        highlightLayer.cornerRadius = 3.0
        layer.addSublayer(highlightLayer)

        spotlightRingLayer.isHidden = true
        spotlightRingLayer.borderWidth = 1.8
        spotlightRingLayer.cornerRadius = 6.0
        layer.addSublayer(spotlightRingLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        repositionLayers()
    }

    func setHighlight(pageBounds: CGRect, color: UIColor) {
        currentHighlightPageBounds = pageBounds
        currentHighlightColor = color
        repositionLayers()
    }

    func clearHighlight() {
        currentHighlightPageBounds = nil
        currentHighlightColor = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        highlightLayer.isHidden = true
        CATransaction.commit()
    }

    func setSpotlight(linePageBounds: CGRect, tokenPageBounds: CGRect, accentColor: UIColor) {
        currentSpotlightLinePageBounds = linePageBounds
        currentSpotlightTokenPageBounds = tokenPageBounds
        currentSpotlightColor = accentColor
        repositionLayers()
    }

    func clearSpotlight() {
        currentSpotlightLinePageBounds = nil
        currentSpotlightTokenPageBounds = nil
        currentSpotlightColor = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spotlightLineLayer.isHidden = true
        spotlightRingLayer.isHidden = true
        CATransaction.commit()
    }

    func clearAll() {
        clearHighlight()
        clearSpotlight()
    }

    private func repositionLayers() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        if let rect = currentHighlightPageBounds,
           let color = currentHighlightColor,
           let local = convertPageRectToLocal(rect) {
            highlightLayer.frame = local
            highlightLayer.backgroundColor = color.withAlphaComponent(0.42).cgColor
            highlightLayer.isHidden = false
        } else {
            highlightLayer.isHidden = true
        }

        if let lineRect = currentSpotlightLinePageBounds,
           let tokenRect = currentSpotlightTokenPageBounds,
           let accent = currentSpotlightColor,
           let localLine = convertPageRectToLocal(lineRect),
           let localRing = convertPageRectToLocal(tokenRect) {
            spotlightLineLayer.frame = localLine
            spotlightLineLayer.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.22).cgColor
            spotlightLineLayer.isHidden = false

            spotlightRingLayer.frame = localRing
            spotlightRingLayer.cornerRadius = min(7.0, localRing.height * 0.34)
            spotlightRingLayer.backgroundColor = accent.withAlphaComponent(0.14).cgColor
            spotlightRingLayer.borderColor = accent.withAlphaComponent(0.88).cgColor
            spotlightRingLayer.isHidden = false
        } else {
            spotlightLineLayer.isHidden = true
            spotlightRingLayer.isHidden = true
        }
    }

    private func convertPageRectToLocal(_ pageRect: CGRect) -> CGRect? {
        guard let page, let pdfView else { return nil }
        if window != nil, isDescendant(of: pdfView) {
            let rectInPDFView = pdfView.convert(pageRect, from: page)
            let localRect = convert(rectInPDFView, from: pdfView)
            if localRect.origin.x.isFinite, localRect.origin.y.isFinite,
               localRect.width.isFinite, localRect.height.isFinite,
               localRect.width > 0, localRect.height > 0 {
                return localRect
            }
        }
        let pageBox = page.bounds(for: pdfView.displayBox)
        return Self.mapPageRectToOverlayBounds(pageRect: pageRect, pageBox: pageBox, overlayBounds: bounds)
    }

    /// PDF sayfa uzayındaki (sol-alt orijinli) kelime dikdörtgenini UIView (sol-üst orijinli) koordinatına çevirir.
    nonisolated static func mapPageRectToOverlayBounds(
        pageRect: CGRect,
        pageBox: CGRect,
        overlayBounds: CGRect
    ) -> CGRect? {
        guard pageBox.width > 0, pageBox.height > 0,
              overlayBounds.width > 0, overlayBounds.height > 0 else {
            return nil
        }
        let scaleX = overlayBounds.width / pageBox.width
        let scaleY = overlayBounds.height / pageBox.height
        let x = (pageRect.minX - pageBox.minX) * scaleX
        let y = (pageBox.maxY - pageRect.maxY) * scaleY
        let w = pageRect.width * scaleX
        let h = pageRect.height * scaleY
        guard x.isFinite, y.isFinite, w.isFinite, h.isFinite, w > 0, h > 0 else {
            return nil
        }
        return CGRect(x: x, y: y, width: w, height: h)
    }
}
