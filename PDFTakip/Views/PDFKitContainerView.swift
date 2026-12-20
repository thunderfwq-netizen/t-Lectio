import SwiftUI
import UIKit
import PDFKit
import os

/// PDF görünümüne canlı yakınlaştırma, uzaklaştırma, sığdırma ve aktif kelimeye odaklanma komutu gönderir.
struct PDFZoomCommand: Equatable {
    enum Action: Equatable {
        case zoomIn
        case zoomOut
        case fitPage
        case focusActiveWord
    }

    let id: Int
    let action: Action
}

/// Orijinal PDF sayfası üzerinde PDFPageOverlayViewProvider / CALayer vurgusu, akıllı otomatik kaydırma/yakınlaştırma ve dokunarak atlama sunan köprü.
struct PDFKitContainerView: UIViewRepresentable {
    let pdfDocument: PDFDocument
    let tokens: [WordToken]
    let tokensByPage: [Int: [WordToken]]
    let activeWordIndex: Int
    let highlightColor: UIColor
    let isTrackingActive: Bool
    var autoScrollEnabled: Bool = true
    var autoScrollBehavior: AutoScrollBehavior = .comfortable
    var autoZoomBehavior: AutoZoomBehavior = .preserveUser
    var autoScrollSmoothness: AutoScrollSmoothness = .balanced
    var zoomCommand: PDFZoomCommand? = nil
    var spotlightFlashToken: Int = 0
    var bottomContentInset: CGFloat = 140
    let onTapWordIndex: (Int) -> Void
    let onManualPageChanged: (Int) -> Void
    var onZoomPercentChanged: ((Int) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.usePageViewController(false)
        pdfView.pageShadowsEnabled = false
        pdfView.interpolationQuality = .low
        pdfView.maxScaleFactor = 5.0
        context.coordinator.pdfView = pdfView
        pdfView.pageOverlayViewProvider = context.coordinator
        // İlk yükleme ve mod geçişi sırasında PDFViewPageChanged olayının sayfa 0'a sıfırlamasını engelle
        context.coordinator.beginProgrammaticScroll(duration: 0.90)
        pdfView.document = pdfDocument

        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tapGesture.cancelsTouchesInView = false
        pdfView.addGestureRecognizer(tapGesture)

        context.coordinator.startObserving(for: pdfView)

        // Odak -> PDF geçişinde PDFView yerleşir yerleşmez başlangıç ölçeğini kilitle ve tam aktif sayfa+kelimeye git
        let initialIndex = activeWordIndex
        let initialColor = highlightColor
        DispatchQueue.main.async {
            let fitScale = pdfView.scaleFactorForSizeToFit
            if fitScale > 0 && fitScale.isFinite {
                pdfView.minScaleFactor = fitScale * 0.70
                pdfView.scaleFactor = fitScale
                pdfView.autoScales = false
            }
            context.coordinator.applyBottomContentInset(bottomContentInset, in: pdfView)
            context.coordinator.reportZoomPercentIfNeeded(for: pdfView)
            context.coordinator.updateHighlight(in: pdfView, wordIndex: initialIndex, color: initialColor, forceScroll: true)
        }
        // SwiftUI geçiş animasyonu bitip PDFView bounds kesinleştikten sonra tam kelime hizalamasını garantile
        context.coordinator.scheduleInitialAlignment(for: pdfView)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        let wasTracking = context.coordinator.wasTrackingActive
        context.coordinator.parent = self
        context.coordinator.wasTrackingActive = isTrackingActive
        context.coordinator.applyBottomContentInset(bottomContentInset, in: pdfView)

        if pdfView.document !== pdfDocument {
            context.coordinator.clearExistingHighlight()
            context.coordinator.resetInteractionState()
            pdfView.autoScales = true
            pdfView.document = pdfDocument
            DispatchQueue.main.async {
                let fitScale = pdfView.scaleFactorForSizeToFit
                if fitScale > 0 && fitScale.isFinite {
                    pdfView.minScaleFactor = fitScale * 0.70
                    pdfView.scaleFactor = fitScale
                    pdfView.autoScales = false
                }
                context.coordinator.reportZoomPercentIfNeeded(for: pdfView)
            }
        }

        // Dinleme/Demo yeni başladığında akıllı yakınlaştırma veya sayfaya sığdır profilini uygula
        if isTrackingActive && !wasTracking && autoScrollEnabled {
            context.coordinator.applyAutoZoomOnTrackingStart(in: pdfView)
        }

        if let command = zoomCommand, command.id != context.coordinator.lastHandledZoomCommandID {
            context.coordinator.lastHandledZoomCommandID = command.id
            context.coordinator.handleZoomCommand(command, in: pdfView)
        }

        let triggerSpotlight = (spotlightFlashToken != context.coordinator.lastSpotlightToken && spotlightFlashToken > 0)
        if triggerSpotlight {
            context.coordinator.lastSpotlightToken = spotlightFlashToken
        }

        context.coordinator.updateHighlight(
            in: pdfView,
            wordIndex: activeWordIndex,
            color: highlightColor,
            forceScroll: triggerSpotlight,
            showSpotlight: triggerSpotlight
        )
    }

    static func dismantleUIView(_ uiView: PDFView, coordinator: Coordinator) {
        coordinator.stopObserving()
        coordinator.clearExistingHighlight()
        coordinator.clearAllOverlayViews()
        uiView.pageOverlayViewProvider = nil
    }

    final class Coordinator: NSObject, PDFPageOverlayViewProvider {
        private static let signposter = OSSignposter(subsystem: "com.tlectio.app", category: .pointsOfInterest)

        var parent: PDFKitContainerView
        weak var pdfView: PDFView?

        private var lastHighlightedIndex: Int = -1
        private var lastHighlightColor: UIColor?
        var lastSpotlightToken: Int = 0
        var lastHandledZoomCommandID: Int = 0
        var wasTrackingActive: Bool = false

        private var overlayViewsByPage: [ObjectIdentifier: WordHighlightOverlayView] = [:]
        private weak var activeOverlayPage: PDFPage?
        private var activeTokenBounds: CGRect?
        private var activeTokenColor: UIColor?
        private weak var spotlightOverlayPage: PDFPage?
        private var spotlightLineBounds: CGRect?
        private var spotlightTokenBounds: CGRect?
        private var spotlightAccentColor: UIColor?
        private var spotlightClearWorkItem: DispatchWorkItem?
        private var isProgrammaticScroll: Bool = false
        private var isProgrammaticZoom: Bool = false
        private var programmaticScrollResetWorkItem: DispatchWorkItem?
        private var programmaticZoomResetWorkItem: DispatchWorkItem?
        private var userManualInteractionUntil: Date = .distantPast
        private var userManuallyAdjustedZoom: Bool = false
        private var lastReportedZoomPercent: Int = -1
        private var pageChangeObserver: NSObjectProtocol?
        private var scaleChangeObserver: NSObjectProtocol?
        private var initialAlignmentWorkItem: DispatchWorkItem?
        private var zoomReportWorkItem: DispatchWorkItem?
        private weak var cachedScrollView: UIScrollView?
        private var lastAppliedBottomInset: CGFloat = -1

        func applyBottomContentInset(_ bottomInset: CGFloat, in pdfView: PDFView) {
            guard abs(bottomInset - lastAppliedBottomInset) >= 1 else { return }
            guard let sv = findScrollView(in: pdfView) else { return }
            lastAppliedBottomInset = bottomInset
            var inset = sv.contentInset
            inset.bottom = bottomInset
            sv.contentInset = inset
            var indicatorInset = sv.verticalScrollIndicatorInsets
            indicatorInset.bottom = bottomInset
            sv.verticalScrollIndicatorInsets = indicatorInset
        }

        init(parent: PDFKitContainerView) {
            self.parent = parent
        }

        deinit {
            cancelPendingWorkItems()
            stopObserving()
        }

        private func cancelPendingWorkItems() {
            initialAlignmentWorkItem?.cancel()
            initialAlignmentWorkItem = nil
            programmaticScrollResetWorkItem?.cancel()
            programmaticScrollResetWorkItem = nil
            programmaticZoomResetWorkItem?.cancel()
            programmaticZoomResetWorkItem = nil
            spotlightClearWorkItem?.cancel()
            spotlightClearWorkItem = nil
            zoomReportWorkItem?.cancel()
            zoomReportWorkItem = nil
        }

        func scheduleInitialAlignment(for pdfView: PDFView) {
            initialAlignmentWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self, weak pdfView] in
                guard let self, let pdfView else { return }
                let targetIndex = self.parent.activeWordIndex
                let targetColor = self.parent.highlightColor
                self.reportZoomPercentIfNeeded(for: pdfView)
                self.updateHighlight(in: pdfView, wordIndex: targetIndex, color: targetColor, forceScroll: true)
            }
            initialAlignmentWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20, execute: work)
        }

        func resetInteractionState() {
            cancelPendingWorkItems()
            userManualInteractionUntil = .distantPast
            userManuallyAdjustedZoom = false
            lastReportedZoomPercent = -1
            cachedScrollView = nil
            clearAllOverlayViews()
        }

        // MARK: - PDFPageOverlayViewProvider (CALayer tabanlı, sıfır döşeme yeniden çizimi)

        func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
            let key = ObjectIdentifier(page)
            if let existing = overlayViewsByPage[key] {
                return existing
            }
            let overlay = WordHighlightOverlayView(page: page, pdfView: view)
            overlayViewsByPage[key] = overlay
            applyPendingOverlayState(to: overlay, for: page)
            return overlay
        }

        func pdfView(_ view: PDFView, willEndDisplayingOverlayView overlayView: UIView, for page: PDFPage) {
            (overlayView as? WordHighlightOverlayView)?.clearAll()
            overlayViewsByPage.removeValue(forKey: ObjectIdentifier(page))
        }

        func clearAllOverlayViews() {
            for overlay in overlayViewsByPage.values {
                overlay.clearAll()
            }
            overlayViewsByPage.removeAll(keepingCapacity: false)
        }

        private func applyPendingOverlayState(to overlay: WordHighlightOverlayView, for page: PDFPage) {
            if activeOverlayPage === page, let bounds = activeTokenBounds, let color = activeTokenColor {
                overlay.setHighlight(pageBounds: bounds, color: color)
            } else {
                overlay.clearHighlight()
            }
            if spotlightOverlayPage === page,
               let lineBounds = spotlightLineBounds,
               let tokenBounds = spotlightTokenBounds,
               let color = spotlightAccentColor {
                overlay.setSpotlight(linePageBounds: lineBounds, tokenPageBounds: tokenBounds, accentColor: color)
            } else {
                overlay.clearSpotlight()
            }
        }

        func startObserving(for pdfView: PDFView) {
            stopObserving()
            pageChangeObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewPageChanged,
                object: pdfView,
                queue: .main
            ) { [weak self] _ in
                self?.handlePageChanged()
            }

            scaleChangeObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewScaleChanged,
                object: pdfView,
                queue: .main
            ) { [weak self] _ in
                self?.handleScaleChanged()
            }
        }

        func stopObserving() {
            programmaticScrollResetWorkItem?.cancel()
            programmaticScrollResetWorkItem = nil
            programmaticZoomResetWorkItem?.cancel()
            programmaticZoomResetWorkItem = nil
            if let obs = pageChangeObserver {
                NotificationCenter.default.removeObserver(obs)
                pageChangeObserver = nil
            }
            if let obs = scaleChangeObserver {
                NotificationCenter.default.removeObserver(obs)
                scaleChangeObserver = nil
            }
        }

        private func beginProgrammaticZoom(duration: TimeInterval = 0.40) {
            isProgrammaticZoom = true
            programmaticZoomResetWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.isProgrammaticZoom = false
            }
            programmaticZoomResetWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
        }

        func reportZoomPercentIfNeeded(for pdfView: PDFView, immediate: Bool = true) {
            let fit = pdfView.scaleFactorForSizeToFit
            guard fit > 0, fit.isFinite, pdfView.scaleFactor.isFinite else { return }
            let pct = max(50, min(500, Int(round((pdfView.scaleFactor / fit) * 100.0))))
            guard abs(pct - lastReportedZoomPercent) >= 2 || lastReportedZoomPercent < 0 else { return }
            if immediate {
                zoomReportWorkItem?.cancel()
                zoomReportWorkItem = nil
                lastReportedZoomPercent = pct
                parent.onZoomPercentChanged?(pct)
                return
            }
            zoomReportWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.lastReportedZoomPercent = pct
                self.parent.onZoomPercentChanged?(pct)
            }
            zoomReportWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
        }

        private func handleScaleChanged() {
            guard let pdfView = pdfView else { return }
            // Kullanıcı yakınlaştırma yaptıktan sonra SwiftUI yeniden çizimlerinin ölçeği sıfırlamasını engelle
            if pdfView.autoScales {
                let fit = pdfView.scaleFactorForSizeToFit
                if fit > 0 && abs(pdfView.scaleFactor - fit) > 0.02 {
                    pdfView.autoScales = false
                }
            }
            if !isProgrammaticZoom {
                userManuallyAdjustedZoom = true
                userManualInteractionUntil = Date().addingTimeInterval(2.6)
            }
            reportZoomPercentIfNeeded(for: pdfView, immediate: false)
        }

        func applyAutoZoomOnTrackingStart(in pdfView: PDFView) {
            guard !userManuallyAdjustedZoom else { return }
            let fit = pdfView.scaleFactorForSizeToFit
            guard fit > 0 && fit.isFinite else { return }

            let targetScale: CGFloat?
            switch parent.autoZoomBehavior {
            case .preserveUser:
                targetScale = nil
            case .smartReadingZoom:
                let desired = min(pdfView.maxScaleFactor, fit * 1.35)
                targetScale = (abs(pdfView.scaleFactor - desired) > fit * 0.06) ? desired : nil
            case .fitWidth:
                targetScale = (abs(pdfView.scaleFactor - fit) > fit * 0.04) ? fit : nil
            }

            guard let newScale = targetScale else { return }
            animateScale(to: newScale, in: pdfView, recenterActiveWord: true)
        }

        func handleZoomCommand(_ command: PDFZoomCommand, in pdfView: PDFView) {
            let fit = pdfView.scaleFactorForSizeToFit
            guard fit > 0 && fit.isFinite else { return }
            let minScale = max(0.35, pdfView.minScaleFactor)
            let maxScale = max(minScale, pdfView.maxScaleFactor)

            switch command.action {
            case .zoomIn:
                userManuallyAdjustedZoom = true
                userManualInteractionUntil = .distantPast
                let nextScale = min(maxScale, pdfView.scaleFactor * 1.25)
                animateScale(to: nextScale, in: pdfView, recenterActiveWord: false, centerPage: true)
            case .zoomOut:
                userManuallyAdjustedZoom = true
                userManualInteractionUntil = .distantPast
                let nextScale = max(minScale, pdfView.scaleFactor / 1.25)
                animateScale(to: nextScale, in: pdfView, recenterActiveWord: false, centerPage: true)
            case .fitPage:
                userManuallyAdjustedZoom = false
                userManualInteractionUntil = .distantPast
                animateScale(to: fit, in: pdfView, recenterActiveWord: false, centerPage: true)
            case .focusActiveWord:
                userManualInteractionUntil = .distantPast
                updateHighlight(
                    in: pdfView,
                    wordIndex: parent.activeWordIndex,
                    color: parent.highlightColor,
                    forceScroll: true,
                    showSpotlight: true
                )
            }
        }

        private func animateScale(
            to targetScale: CGFloat,
            in pdfView: PDFView,
            recenterActiveWord: Bool,
            centerPage: Bool = false
        ) {
            let clamped = max(pdfView.minScaleFactor, min(pdfView.maxScaleFactor, targetScale))
            let oldScale = max(0.01, pdfView.scaleFactor)
            let ratio = clamped / oldScale

            // Mevcut dikey görünüm merkezini yakala ki yakınlaştırma sayfayı tam ortadan büyütsün
            let scrollView = findScrollView(in: pdfView)
            let capturedMidY: CGFloat? = scrollView.map { sv in
                sv.contentOffset.y + sv.bounds.height * 0.5
            }

            pdfView.autoScales = false
            let duration = min(0.32, parent.autoScrollSmoothness.animationDuration)
            beginProgrammaticZoom(duration: duration + 0.12)
            beginProgrammaticScroll(duration: duration + 0.18)

            UIView.animate(
                withDuration: duration,
                delay: 0,
                options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]
            ) {
                pdfView.scaleFactor = clamped
                pdfView.layoutIfNeeded()
                if centerPage, let sv = scrollView {
                    let insets = sv.adjustedContentInset
                    let visibleW = sv.bounds.width
                    let visibleH = sv.bounds.height

                    // Yatayda sayfayı tam ortala
                    let minX = -insets.left
                    let maxX = max(minX, sv.contentSize.width - visibleW + insets.right)
                    let centeredX = (sv.contentSize.width > visibleW)
                        ? (sv.contentSize.width - visibleW) * 0.5
                        : minX
                    let targetX = max(minX, min(maxX, centeredX))

                    // Dikeyde kullanıcının baktığı sayfa merkezini koru
                    let minY = -insets.top
                    let maxY = max(minY, sv.contentSize.height - visibleH + insets.bottom)
                    let targetY: CGFloat
                    if let oldMidY = capturedMidY {
                        let newMidY = oldMidY * ratio
                        targetY = max(minY, min(maxY, newMidY - visibleH * 0.5))
                    } else {
                        targetY = sv.contentOffset.y
                    }
                    sv.setContentOffset(CGPoint(x: targetX, y: targetY), animated: false)
                }
            } completion: { [weak self, weak pdfView] _ in
                guard let self, let pdfView else { return }
                self.reportZoomPercentIfNeeded(for: pdfView)
                if recenterActiveWord,
                   self.parent.activeWordIndex >= 0,
                   self.parent.activeWordIndex < self.parent.tokens.count {
                    let token = self.parent.tokens[self.parent.activeWordIndex]
                    if token.bounds != .zero, let page = pdfView.document?.page(at: token.pageIndex) {
                        self.scrollToKeepTokenVisible(tokenBounds: token.bounds, on: page, in: pdfView, forceScroll: true)
                    }
                }
            }
        }

        private func handlePageChanged() {
            guard !isProgrammaticScroll, !parent.isTrackingActive else { return }
            guard let pdfView = pdfView,
                  let currentPage = pdfView.currentPage,
                  let pageIndex = pdfView.document?.index(for: currentPage) else { return }
            // Yalnızca kullanıcı gerçekten kaydırıyorsa manuel sayfa değişimi olarak kabul et
            if let scrollView = findScrollView(in: pdfView),
               !(scrollView.isDragging || scrollView.isDecelerating || scrollView.isTracking) {
                return
            }

            // Aktif kelime zaten bu sayfadaysa dokunma; kullanıcı başka sayfaya kaydırdıysa o sayfanın ilk kelimesine eşitle
            if parent.activeWordIndex >= 0,
               parent.activeWordIndex < parent.tokens.count,
               parent.tokens[parent.activeWordIndex].pageIndex == pageIndex {
                return
            }

            if let firstToken = parent.tokensByPage[pageIndex]?.first {
                lastHighlightedIndex = firstToken.index
                parent.onManualPageChanged(firstToken.index)
            }
        }

        func clearSpotlightAnnotations() {
            spotlightClearWorkItem?.cancel()
            spotlightClearWorkItem = nil
            if let page = spotlightOverlayPage {
                overlayViewsByPage[ObjectIdentifier(page)]?.clearSpotlight()
            }
            spotlightOverlayPage = nil
            spotlightLineBounds = nil
            spotlightTokenBounds = nil
            spotlightAccentColor = nil
        }

        func clearExistingHighlight() {
            clearSpotlightAnnotations()
            if let page = activeOverlayPage {
                overlayViewsByPage[ObjectIdentifier(page)]?.clearHighlight()
            }
            activeOverlayPage = nil
            activeTokenBounds = nil
            activeTokenColor = nil
            lastHighlightedIndex = -1
        }

        private func findScrollView(in view: UIView) -> UIScrollView? {
            if view === pdfView, let cached = cachedScrollView, cached.isDescendant(of: view) {
                return cached
            }
            for subview in view.subviews {
                if let scrollView = subview as? UIScrollView {
                    if view === pdfView { cachedScrollView = scrollView }
                    return scrollView
                }
                if let nested = findScrollView(in: subview) {
                    if view === pdfView { cachedScrollView = nested }
                    return nested
                }
            }
            return nil
        }

        func beginProgrammaticScroll(duration: TimeInterval = 0.35) {
            isProgrammaticScroll = true
            programmaticScrollResetWorkItem?.cancel()
            let workItem = DispatchWorkItem { [weak self] in
                self?.isProgrammaticScroll = false
            }
            programmaticScrollResetWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
        }

        func updateHighlight(in pdfView: PDFView, wordIndex: Int, color: UIColor, forceScroll: Bool = false, showSpotlight: Bool = false) {
            guard wordIndex >= 0, wordIndex < parent.tokens.count else { return }
            if !forceScroll && !showSpotlight && wordIndex == lastHighlightedIndex && lastHighlightColor == color {
                return
            }

            let signpostID = Self.signposter.makeSignpostID()
            let signpostState = Self.signposter.beginInterval("PDFHighlightUpdate", id: signpostID)
            defer { Self.signposter.endInterval("PDFHighlightUpdate", signpostState) }

            let token = parent.tokens[wordIndex]
            guard let page = pdfView.document?.page(at: token.pageIndex) else { return }

            // Eski sayfadaki vurguyu yalnızca sayfa değiştiyse temizle
            if let prevPage = activeOverlayPage, prevPage !== page {
                overlayViewsByPage[ObjectIdentifier(prevPage)]?.clearHighlight()
            }
            if !showSpotlight {
                clearSpotlightAnnotations()
            }

            if token.bounds != .zero {
                let paddedBounds = token.bounds.insetBy(dx: -2.0, dy: -1.5)
                activeOverlayPage = page
                activeTokenBounds = paddedBounds
                activeTokenColor = color

                if let overlay = overlayViewsByPage[ObjectIdentifier(page)] {
                    overlay.setHighlight(pageBounds: paddedBounds, color: color)
                }

                if showSpotlight {
                    applySpotlightFlash(for: token, on: page, color: color)
                }

                scrollToKeepTokenVisible(tokenBounds: token.bounds, on: page, in: pdfView, forceScroll: forceScroll)
            } else {
                clearExistingHighlight()
                if forceScroll || pdfView.currentPage !== page {
                    jumpToPagePreservingZoom(page, in: pdfView)
                }
            }

            lastHighlightedIndex = wordIndex
            lastHighlightColor = color
        }

        /// Uygulamaya/PiP'ten dönüşte aktif satırı ve kelimeyi 1.6 saniyelik belirgin çerçeveyle vurgular.
        private func applySpotlightFlash(for token: WordToken, on page: PDFPage, color: UIColor) {
            clearSpotlightAnnotations()
            let pageTokens = parent.tokensByPage[token.pageIndex] ?? []
            let yTol = max(4.5, token.bounds.height * 0.6)
            var lineRect = token.bounds
            for candidate in pageTokens where candidate.bounds != .zero {
                if candidate.bounds.width > 0,
                   candidate.bounds.height <= max(24.0, token.bounds.height * 2.5),
                   abs(candidate.bounds.midY - token.bounds.midY) <= yTol {
                    lineRect = lineRect.union(candidate.bounds)
                }
            }
            let paddedLine = lineRect.insetBy(dx: -5.0, dy: -3.0)
            let paddedRing = token.bounds.insetBy(dx: -5.5, dy: -4.5)

            spotlightOverlayPage = page
            spotlightLineBounds = paddedLine
            spotlightTokenBounds = paddedRing
            spotlightAccentColor = color

            if let overlay = overlayViewsByPage[ObjectIdentifier(page)] {
                overlay.setSpotlight(linePageBounds: paddedLine, tokenPageBounds: paddedRing, accentColor: color)
            }

            let work = DispatchWorkItem { [weak self] in
                self?.clearSpotlightAnnotations()
            }
            spotlightClearWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
        }

        /// Mevcut yakınlaştırma oranını (scaleFactor) koruyarak, seçili kaydırma moduna göre aktif kelimeyi akıcı biçimde ekranda tutar.
        private func scrollToKeepTokenVisible(tokenBounds: CGRect, on page: PDFPage, in pdfView: PDFView, forceScroll: Bool) {
            guard let scrollView = findScrollView(in: pdfView) else {
                if forceScroll || pdfView.currentPage !== page {
                    jumpToPagePreservingZoom(page, in: pdfView)
                }
                return
            }

            // Kullanıcı parmağıyla kaydırıyor veya yakınlaştırıyorsa ekranı elinden alma; 3 sn nazik bekleme tanı
            if !forceScroll && (scrollView.isTracking || scrollView.isDragging || scrollView.isZooming || scrollView.isDecelerating) {
                userManualInteractionUntil = Date().addingTimeInterval(3.0)
                return
            }
            if !forceScroll && Date() < userManualInteractionUntil {
                return
            }

            let rectInView = pdfView.convert(tokenBounds, from: page)
            guard rectInView.origin.x.isFinite, rectInView.origin.y.isFinite,
                  rectInView.width.isFinite, rectInView.height.isFinite,
                  (rectInView.width > 0 || rectInView.height > 0),
                  pdfView.bounds.height > 0, pdfView.bounds.width > 0 else {
                if forceScroll || pdfView.currentPage !== page {
                    jumpToPagePreservingZoom(page, in: pdfView)
                }
                return
            }

            if !forceScroll && !parent.autoScrollEnabled {
                return
            }

            // Yalnızca Sayfa modunda: aktif sayfa ekrandaysa kaydırma yapma, yalnızca yeni sayfaya geçildiğinde kaydır
            if !forceScroll && parent.autoScrollBehavior == .pageOnly && pdfView.currentPage === page {
                return
            }

            let topSafe: CGFloat
            let bottomSafe: CGFloat
            switch parent.autoScrollBehavior {
            case .comfortable:
                topSafe = pdfView.bounds.height * (parent.isTrackingActive ? 0.14 : 0.12)
                bottomSafe = pdfView.bounds.height * (parent.isTrackingActive ? 0.58 : 0.76)
            case .centered:
                topSafe = pdfView.bounds.height * (parent.isTrackingActive ? 0.27 : 0.14)
                bottomSafe = pdfView.bounds.height * (parent.isTrackingActive ? 0.42 : 0.74)
            case .pageOnly:
                topSafe = pdfView.bounds.height * 0.10
                bottomSafe = pdfView.bounds.height * 0.72
            }

            let horizontalSafeLeft: CGFloat = 20
            let horizontalSafeRight: CGFloat = 56

            let isVerticallyVisible = rectInView.minY >= topSafe && rectInView.maxY <= bottomSafe
            let isHorizontallyVisible = rectInView.minX >= horizontalSafeLeft && rectInView.maxX <= (pdfView.bounds.width - horizontalSafeRight)

            if !forceScroll && isVerticallyVisible && isHorizontallyVisible {
                return
            }

            let inset = scrollView.adjustedContentInset
            let minOffsetX = -inset.left
            let maxOffsetX = max(minOffsetX, scrollView.contentSize.width - scrollView.bounds.width + inset.right)
            let minOffsetY = -inset.top
            let maxOffsetY = max(minOffsetY, scrollView.contentSize.height - scrollView.bounds.height + inset.bottom)

            var targetX = scrollView.contentOffset.x
            var targetY = scrollView.contentOffset.y

            // Dikey otomatik kaydırma: okunan satırı ideal odak yüksekliğine (%34) akıcı biçimde getir
            if forceScroll || !isVerticallyVisible {
                let desiredYInView = pdfView.bounds.height * 0.34
                let deltaY = rectInView.midY - desiredYInView
                targetY = min(max(scrollView.contentOffset.y + deltaY, minOffsetY), maxOffsetY)
            }

            // Yatay akıllı kolon takibi: yakınlaştırıldığında sonraki kelimelere yer bırakacak şekilde sola hizala (%35)
            let isHorizontallyScrollable = scrollView.contentSize.width > scrollView.bounds.width + 2
            if isHorizontallyScrollable && (forceScroll || !isHorizontallyVisible) {
                let desiredXInView = pdfView.bounds.width * 0.35
                let deltaX = rectInView.midX - desiredXInView
                targetX = min(max(scrollView.contentOffset.x + deltaX, minOffsetX), maxOffsetX)
            }

            let movedX = abs(targetX - scrollView.contentOffset.x) > 1.5
            let movedY = abs(targetY - scrollView.contentOffset.y) > 1.5
            guard movedX || movedY else { return }

            // Ölçeğin kilitli olduğundan emin ol; UIScrollView.contentOffset scaleFactor'a asla dokunmaz
            if pdfView.autoScales {
                pdfView.autoScales = false
            }

            let animDuration = forceScroll ? 0.22 : parent.autoScrollSmoothness.animationDuration
            beginProgrammaticScroll(duration: animDuration + 0.12)

            UIView.animate(
                withDuration: animDuration,
                delay: 0,
                options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]
            ) {
                scrollView.contentOffset = CGPoint(x: targetX, y: targetY)
            }
        }

        private func jumpToPagePreservingZoom(_ page: PDFPage, in pdfView: PDFView) {
            let savedScale = pdfView.scaleFactor
            pdfView.autoScales = false
            beginProgrammaticScroll(duration: 0.25)
            pdfView.go(to: page)
            if savedScale > 0 && savedScale.isFinite && abs(pdfView.scaleFactor - savedScale) > 0.005 {
                pdfView.scaleFactor = savedScale
            }
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let pdfView = pdfView else { return }
            let locationInView = recognizer.location(in: pdfView)
            guard let page = pdfView.page(for: locationInView, nearest: true),
                  let pageIndex = pdfView.document?.index(for: page) else {
                return
            }

            let pagePoint = pdfView.convert(locationInView, to: page)

            // Tıklanan sayfadaki en yakın kelimeyi O(1) sözlükten bul
            let pageTokens = (parent.tokensByPage[pageIndex] ?? []).filter { $0.bounds != .zero }
            guard !pageTokens.isEmpty else { return }

            if let exact = pageTokens.first(where: { $0.bounds.insetBy(dx: -6, dy: -6).contains(pagePoint) }) {
                userManualInteractionUntil = .distantPast
                parent.onTapWordIndex(exact.index)
                return
            }

            var closestToken: WordToken?
            var minDistance = CGFloat.greatestFiniteMagnitude
            for token in pageTokens {
                let cx = token.bounds.midX
                let cy = token.bounds.midY
                let dist = hypot(cx - pagePoint.x, cy - pagePoint.y)
                if dist < minDistance {
                    minDistance = dist
                    closestToken = token
                }
            }

            if let best = closestToken, minDistance < 48 {
                userManualInteractionUntil = .distantPast
                parent.onTapWordIndex(best.index)
            }
        }
    }
}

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
