import Foundation
import Observation
import SwiftUI
import UIKit
import AVKit
import AVFoundation
import CoreMedia
import CoreVideo

/// Tek target'lı (Sideloadly / ücretsiz Apple ID uyumlu) Picture-in-Picture (PiP) küçük takip kartı yöneticisi.
/// IOSurface destekli CVPixelBufferPool, boyuta duyarlı net çizim, akıllı kontrast, çoklu düzen ve siyah ekran kurtarma sunar.
@Observable
final class PiPMiniCardManager: NSObject {
    var isPiPActive: Bool = false
    var isPiPPossible: Bool = false

    let displayLayer = AVSampleBufferDisplayLayer()
    private var pipController: AVPictureInPictureController?
    private var possibleObservation: NSKeyValueObservation?
    private var activeObservation: NSKeyValueObservation?
    private var notificationObservers: [NSObjectProtocol] = []

    var onTogglePlayPause: (() -> Void)?
    var onSkipWords: ((Int) -> Void)?
    var isCurrentlyPlayingProvider: (() -> Bool)?
    var onPiPStateChanged: ((Bool) -> Void)?
    var onRestoreToApp: (() -> Void)?

    // Varsayılan 2x Retina netliğinde 640x260 teleprompter kart boyutu (pencere boyutuna göre dinamik güncellenir)
    private var renderSize = CGSize(width: 640, height: 260)
    private var pixelBufferPool: CVPixelBufferPool?
    private var lastFrameSignature: String = ""

    // Son çizilen içerik (PiP açıldığında, yeniden boyutlandığında veya siyah ekran kurtarmada anında yeniden basmak için)
    private var lastRenderParams: (
        prev: String,
        active: String,
        next: String,
        page: String,
        progress: Double,
        wpm: Int,
        listening: Bool,
        color: UIColor,
        theme: PiPCardTheme,
        layout: PiPLayoutMode,
        alertText: String?
    )?

    override init() {
        super.init()
        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = UIColor(red: 0.09, green: 0.10, blue: 0.14, alpha: 1.0).cgColor
        setupPixelBufferPool(for: renderSize)
        setupController()
        setupBlackScreenRecoveryObservers()
    }

    deinit {
        possibleObservation?.invalidate()
        activeObservation?.invalidate()
        for obs in notificationObservers {
            NotificationCenter.default.removeObserver(obs)
        }
        notificationObservers.removeAll()
    }

    private func setupPixelBufferPool(for size: CGSize) {
        let width = max(240, Int(size.width.rounded()))
        let height = max(120, Int(size.height.rounded()))
        let poolAttrs: [String: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey as String: 3
        ]
        // KRİTİK: kCVPixelBufferIOSurfacePropertiesKey olmadan iOS PiP (SpringBoard) siyah ekran gösterir!
        let bufferAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
        ]
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(kCFAllocatorDefault, poolAttrs as CFDictionary, bufferAttrs as CFDictionary, &pool)
        self.pixelBufferPool = pool
    }

    private func setupBlackScreenRecoveryObservers() {
        let nc = NotificationCenter.default
        let decodeFailObs = nc.addObserver(
            forName: .AVSampleBufferDisplayLayerFailedToDecode,
            object: displayLayer,
            queue: .main
        ) { [weak self] _ in
            self?.recoverDisplayLayerAndRedraw()
        }
        let activeObs = nc.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.recoverDisplayLayerAndRedraw()
        }
        let fgObs = nc.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.recoverDisplayLayerAndRedraw()
        }
        let memObs = nc.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            if let pool = self.pixelBufferPool {
                CVPixelBufferPoolFlush(pool, .excessBuffers)
            }
            if !self.isPiPActive {
                self.displayLayer.sampleBufferRenderer.flush()
            }
        }
        notificationObservers = [decodeFailObs, activeObs, fgObs, memObs]
    }

    /// AVSampleBufferDisplayLayer hata veya arka plan geçişi sonrası sıfırlandığında siyah ekranı anında kurtarır.
    func recoverDisplayLayerAndRedraw() {
        if displayLayer.sampleBufferRenderer.status == .failed || displayLayer.sampleBufferRenderer.requiresFlushToResumeDecoding {
            displayLayer.sampleBufferRenderer.flush()
        }
        forceRedrawLastFrame()
    }

    private func setupController() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else { return }
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )
        let controller = AVPictureInPictureController(contentSource: contentSource)
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        self.pipController = controller

        possibleObservation = controller.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] ctrl, _ in
            DispatchQueue.main.async {
                self?.isPiPPossible = ctrl.isPictureInPicturePossible
            }
        }
        activeObservation = controller.observe(\.isPictureInPictureActive, options: [.initial, .new]) { [weak self] ctrl, _ in
            DispatchQueue.main.async {
                self?.isPiPActive = ctrl.isPictureInPictureActive
                self?.onPiPStateChanged?(ctrl.isPictureInPictureActive)
            }
        }
    }

    func togglePiP() {
        guard let controller = pipController else { return }
        if controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        } else {
            recoverDisplayLayerAndRedraw()
            controller.startPictureInPicture()
        }
    }

    func stopPiP() {
        guard let controller = pipController else { return }
        if controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        }
    }

    func invalidatePlaybackState() {
        pipController?.invalidatePlaybackState()
    }

    func forceRedrawLastFrame() {
        lastFrameSignature = ""
        if let p = lastRenderParams {
            updateCard(
                previousWords: p.prev,
                activeWord: p.active,
                nextWords: p.next,
                pageInfo: p.page,
                progress: p.progress,
                wpm: p.wpm,
                isListening: p.listening,
                highlightColor: p.color,
                cardTheme: p.theme,
                layoutMode: p.layout,
                alertBannerText: p.alertText
            )
        }
    }

    /// Uzun Türkçe kelimelerde taşmayı önlemek için metni kutu genişliğine göre otomatik ölçekler.
    static func fittedFontSize(
        for text: String,
        maxWidth: CGFloat,
        maxFontSize: CGFloat,
        minFontSize: CGFloat,
        weight: UIFont.Weight = .bold
    ) -> CGFloat {
        guard !text.isEmpty, maxWidth > 20 else { return maxFontSize }
        let nsText = NSString(string: text)
        var size = maxFontSize
        while size > minFontSize {
            let width = nsText.size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: weight)]).width
            if width <= maxWidth {
                return size
            }
            size -= 1.5
        }
        return minFontSize
    }

    /// WCAG bağıl parlaklık (luminance) hesabıyla vurgu rengi üzerinde en yüksek kontrastlı yazı rengini seçer.
    static func contrastingTextColor(for backgroundColor: UIColor) -> UIColor {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        guard backgroundColor.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return .black
        }
        func linearize(_ c: CGFloat) -> CGFloat {
            return c <= 0.03928 ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
        return luminance > 0.42 ? .black : .white
    }

    /// PiP penceresi yeniden boyutlandırıldığında çizim boyutunu en-boy oranını koruyarak keskinleştirir.
    private func updateRenderSizeIfNeeded(for dimensions: CMVideoDimensions) {
        guard dimensions.width > 0, dimensions.height > 0 else { return }
        let activeScale = (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen.scale) ?? 3.0
        let scale = max(2.0, activeScale)
        let rawW = CGFloat(dimensions.width) * scale
        let rawH = CGFloat(dimensions.height) * scale
        let aspect = max(1.4, min(3.2, rawW / max(1.0, rawH)))

        let clampedW = min(960.0, max(440.0, rawW))
        let clampedH = min(520.0, max(200.0, clampedW / aspect))
        let target = CGSize(width: clampedW.rounded(), height: clampedH.rounded())

        if abs(target.width - renderSize.width) >= 16 || abs(target.height - renderSize.height) >= 16 {
            renderSize = target
            setupPixelBufferPool(for: target)
        }
    }

    /// Aktif kelime, çevreleyen metin ve durum bilgisini yüksek netlikte çizip PiP katmanına aktarır.
    func updateCard(
        previousWords: String,
        activeWord: String,
        nextWords: String,
        pageInfo: String,
        progress: Double,
        wpm: Int,
        isListening: Bool,
        highlightColor: UIColor,
        cardTheme: PiPCardTheme = .dark,
        layoutMode: PiPLayoutMode = .teleprompter,
        alertBannerText: String? = nil
    ) {
        let clampedProgress = max(0.0, min(1.0, progress))
        lastRenderParams = (previousWords, activeWord, nextWords, pageInfo, clampedProgress, wpm, isListening, highlightColor, cardTheme, layoutMode, alertBannerText)

        let pct = Int((clampedProgress * 100.0).rounded())
        let sizeKey = "\(Int(renderSize.width))x\(Int(renderSize.height))"
        let alertKey = alertBannerText ?? ""
        let signature = "\(previousWords)|\(activeWord)|\(nextWords)|\(pageInfo)|\(pct)|\(wpm)|\(isListening)|\(cardTheme.rawValue)|\(layoutMode.rawValue)|\(sizeKey)|\(alertKey)"
        if displayLayer.sampleBufferRenderer.status == .failed || displayLayer.sampleBufferRenderer.requiresFlushToResumeDecoding {
            displayLayer.sampleBufferRenderer.flush()
            lastFrameSignature = ""
        } else if signature == lastFrameSignature {
            return
        }
        lastFrameSignature = signature

        guard let pixelBuffer = renderPixelBuffer(
            previousWords: previousWords,
            activeWord: activeWord,
            nextWords: nextWords,
            pageInfo: pageInfo,
            progress: clampedProgress,
            wpm: wpm,
            isListening: isListening,
            highlightColor: highlightColor,
            cardTheme: cardTheme,
            layoutMode: layoutMode,
            alertBannerText: alertBannerText
        ),
        let sampleBuffer = makeSampleBuffer(from: pixelBuffer) else {
            return
        }

        // Önceki kareyi temizleyip yenisini gecikmesiz ekrana bas
        displayLayer.sampleBufferRenderer.flush()
        displayLayer.sampleBufferRenderer.enqueue(sampleBuffer)
    }

    private func renderPixelBuffer(
        previousWords: String,
        activeWord: String,
        nextWords: String,
        pageInfo: String,
        progress: Double,
        wpm: Int,
        isListening: Bool,
        highlightColor: UIColor,
        cardTheme: PiPCardTheme,
        layoutMode: PiPLayoutMode,
        alertBannerText: String?
    ) -> CVPixelBuffer? {
        let width = Int(renderSize.width)
        let height = Int(renderSize.height)

        var pixelBuffer: CVPixelBuffer?
        let status: CVReturn
        if let pool = pixelBufferPool {
            status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
        } else {
            let attrs: [String: Any] = [
                kCVPixelBufferCGImageCompatibilityKey as String: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
                kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
            ]
            status = CVPixelBufferCreate(
                kCFAllocatorDefault,
                width,
                height,
                kCVPixelFormatType_32BGRA,
                attrs as CFDictionary,
                &pixelBuffer
            )
        }
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        ) else {
            return nil
        }

        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1.0, y: -1.0)

        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }

        let rect = CGRect(origin: .zero, size: renderSize)
        let sx = renderSize.width / 640.0
        let sy = renderSize.height / 260.0
        let u = min(sx, sy)
        let padX = 26.0 * sx

        // Arka plan
        cardTheme.backgroundUIColor.setFill()
        UIRectFill(rect)

        // Üst bilgi çubuğu: Durum rengi (Yeşil: Dinliyor, Kehribar: Duraklatıldı/Uyarı, Gri: Hazır) + WPM yan yana tek satırda
        let isAlertActive = (alertBannerText != nil && !(alertBannerText?.isEmpty ?? true))
        let isPaused = !isListening && !isAlertActive && progress > 0.001
        let dotSize = 12.0 * u
        let dotColor: UIColor = {
            if isAlertActive { return UIColor.systemOrange }
            if isListening { return UIColor.systemGreen }
            if isPaused { return UIColor.systemOrange }
            return UIColor.systemGray
        }()

        let headerFontSize = max(13.0, 18.0 * u)
        let headerY = 16.0 * sy
        let headerRowHeight = 28.0 * sy

        // Sağ tarafta WPM rozeti
        let wpmText = NSString(string: "\(wpm) kelime/dk")
        let wpmAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: max(12.0, 16.5 * u), weight: .bold),
            .foregroundColor: highlightColor
        ]
        let wpmSize = wpmText.size(withAttributes: wpmAttrs)
        let wpmX = renderSize.width - wpmSize.width - padX
        wpmText.draw(at: CGPoint(x: wpmX, y: headerY + (2.0 * sy)), withAttributes: wpmAttrs)

        // Sol tarafta durum noktası + tek satır kırpılmalı durum/sayfa başlığı (asla alt satıra taşmaz)
        dotColor.setFill()
        UIBezierPath(ovalIn: CGRect(x: padX, y: headerY + (5.5 * sy), width: dotSize, height: dotSize)).fill()

        let headerParagraph = NSMutableParagraphStyle()
        headerParagraph.lineBreakMode = .byTruncatingTail
        let headerAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: headerFontSize, weight: isAlertActive ? .heavy : .semibold),
            .foregroundColor: isAlertActive ? UIColor.systemOrange : (isListening ? UIColor.systemGreen : (isPaused ? UIColor.systemOrange : cardTheme.secondaryTextUIColor)),
            .paragraphStyle: headerParagraph
        ]
        let statusText = isAlertActive
            ? (alertBannerText ?? "SIRA SENDE")
            : (isListening ? "CANLI" : (isPaused ? "DURAKLATILDI" : "HAZIR"))
        let pctInt = Int((progress * 100.0).rounded())
        let statusStartX = padX + dotSize + 9.0 * sx
        let maxHeaderW = max(60.0, wpmX - statusStartX - 12.0 * sx)
        NSString(string: "\(statusText)  •  Sayfa \(pageInfo)  •  %\(pctInt)").draw(
            in: CGRect(x: statusStartX, y: headerY, width: maxHeaderW, height: headerRowHeight),
            withAttributes: headerAttrs
        )

        // Ayırıcı çizgi
        let dividerY = 52.0 * sy
        cardTheme.secondaryTextUIColor.withAlphaComponent(0.25).setFill()
        UIRectFill(CGRect(x: padX, y: dividerY, width: renderSize.width - (padX * 2), height: max(1.5, 2.0 * sy)))

        let activeDisplay = activeWord.isEmpty ? "t'Lectio Hazır" : activeWord
        let pillTextColor = Self.contrastingTextColor(for: highlightColor)
        let contentTop = dividerY + (10.0 * sy)
        let barY = renderSize.height - (22.0 * sy)
        let contentHeight = max(80.0, barY - contentTop - (8.0 * sy))
        let contentWidth = renderSize.width - (padX * 2)

        switch layoutMode {
        case .teleprompter:
            // Önceki kelimeler (üst satır)
            let prevParagraph = NSMutableParagraphStyle()
            prevParagraph.alignment = .center
            prevParagraph.lineBreakMode = .byTruncatingHead
            let prevAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: max(15.0, 22.0 * u), weight: .regular),
                .foregroundColor: cardTheme.secondaryTextUIColor,
                .paragraphStyle: prevParagraph
            ]
            NSString(string: previousWords).draw(
                in: CGRect(x: padX, y: contentTop + (4.0 * sy), width: contentWidth, height: 30.0 * sy),
                withAttributes: prevAttrs
            )

            // Aktif kelime kutusu (otomatik font ölçekleme + akıllı kontrast)
            let maxPillTextW = contentWidth - (36.0 * sx)
            let fittedSize = Self.fittedFontSize(
                for: activeDisplay,
                maxWidth: maxPillTextW,
                maxFontSize: 40.0 * u,
                minFontSize: 22.0 * u,
                weight: .bold
            )
            let activeCentered = NSMutableParagraphStyle()
            activeCentered.alignment = .center
            activeCentered.lineBreakMode = .byTruncatingTail
            let activeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fittedSize, weight: .bold),
                .foregroundColor: pillTextColor,
                .paragraphStyle: activeCentered
            ]
            let measured = NSString(string: activeDisplay).size(withAttributes: activeAttrs)
            let pillWidth = min(contentWidth, measured.width + (44.0 * sx))
            let pillHeight = 62.0 * sy
            let pillY = contentTop + (42.0 * sy)
            let pillRect = CGRect(
                x: (renderSize.width - pillWidth) / 2.0,
                y: pillY,
                width: pillWidth,
                height: pillHeight
            )
            highlightColor.setFill()
            UIBezierPath(roundedRect: pillRect, cornerRadius: 16.0 * u).fill()

            let textY = pillRect.minY + max(4.0, (pillRect.height - measured.height) / 2.0)
            NSString(string: activeDisplay).draw(
                in: CGRect(x: pillRect.minX + 10.0 * sx, y: textY, width: pillRect.width - 20.0 * sx, height: measured.height + 4.0),
                withAttributes: activeAttrs
            )

            // Sıradaki kelimeler (alt 2 satır)
            let nextParagraph = NSMutableParagraphStyle()
            nextParagraph.alignment = .center
            nextParagraph.lineBreakMode = .byTruncatingTail
            let nextAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: max(16.0, 24.0 * u), weight: .medium),
                .foregroundColor: cardTheme.primaryTextUIColor,
                .paragraphStyle: nextParagraph
            ]
            NSString(string: nextWords).draw(
                in: CGRect(x: padX, y: pillRect.maxY + (10.0 * sy), width: contentWidth, height: max(30.0, barY - pillRect.maxY - 14.0 * sy)),
                withAttributes: nextAttrs
            )

        case .largeWord:
            // Uzaktan/masadan okuma için dev aktif kelime + altta tek satır sonraki kelime ipucu
            let maxPillTextW = contentWidth - (36.0 * sx)
            let fittedSize = Self.fittedFontSize(
                for: activeDisplay,
                maxWidth: maxPillTextW,
                maxFontSize: 64.0 * u,
                minFontSize: 26.0 * u,
                weight: .heavy
            )
            let activeCentered = NSMutableParagraphStyle()
            activeCentered.alignment = .center
            activeCentered.lineBreakMode = .byTruncatingTail
            let activeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fittedSize, weight: .heavy),
                .foregroundColor: pillTextColor,
                .paragraphStyle: activeCentered
            ]
            let measured = NSString(string: activeDisplay).size(withAttributes: activeAttrs)
            let pillWidth = min(contentWidth, measured.width + (52.0 * sx))
            let pillHeight = min(contentHeight * 0.66, max(76.0 * sy, measured.height + 28.0 * sy))
            let pillY = contentTop + (12.0 * sy)
            let pillRect = CGRect(
                x: (renderSize.width - pillWidth) / 2.0,
                y: pillY,
                width: pillWidth,
                height: pillHeight
            )
            highlightColor.setFill()
            UIBezierPath(roundedRect: pillRect, cornerRadius: 20.0 * u).fill()

            let textY = pillRect.minY + max(4.0, (pillRect.height - measured.height) / 2.0)
            NSString(string: activeDisplay).draw(
                in: CGRect(x: pillRect.minX + 12.0 * sx, y: textY, width: pillRect.width - 24.0 * sx, height: measured.height + 4.0),
                withAttributes: activeAttrs
            )

            let nextPreview = nextWords.split(separator: " ").prefix(4).joined(separator: " ")
            let nextParagraph = NSMutableParagraphStyle()
            nextParagraph.alignment = .center
            nextParagraph.lineBreakMode = .byTruncatingTail
            let nextAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: max(15.0, 22.0 * u), weight: .medium),
                .foregroundColor: cardTheme.secondaryTextUIColor,
                .paragraphStyle: nextParagraph
            ]
            NSString(string: nextPreview).draw(
                in: CGRect(x: padX, y: pillRect.maxY + (12.0 * sy), width: contentWidth, height: 30.0 * sy),
                withAttributes: nextAttrs
            )

        case .inlineSentence:
            // Cümle bütünlüğünü koruyan satır içi vurgulu akış
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.lineSpacing = 8.0 * sy
            paragraph.lineBreakMode = .byTruncatingTail

            let baseFontSize = max(18.0, 27.0 * u)
            let attributed = NSMutableAttributedString()
            if !previousWords.isEmpty {
                attributed.append(NSAttributedString(string: previousWords + " ", attributes: [
                    .font: UIFont.systemFont(ofSize: baseFontSize, weight: .regular),
                    .foregroundColor: cardTheme.secondaryTextUIColor,
                    .paragraphStyle: paragraph
                ]))
            }
            attributed.append(NSAttributedString(string: " \(activeDisplay) ", attributes: [
                .font: UIFont.systemFont(ofSize: baseFontSize + (2.0 * u), weight: .bold),
                .foregroundColor: pillTextColor,
                .backgroundColor: highlightColor,
                .paragraphStyle: paragraph
            ]))
            if !nextWords.isEmpty {
                attributed.append(NSAttributedString(string: " " + nextWords, attributes: [
                    .font: UIFont.systemFont(ofSize: baseFontSize, weight: .medium),
                    .foregroundColor: cardTheme.primaryTextUIColor,
                    .paragraphStyle: paragraph
                ]))
            }
            let textRect = CGRect(
                x: padX,
                y: contentTop + (14.0 * sy),
                width: contentWidth,
                height: contentHeight - (16.0 * sy)
            )
            attributed.draw(with: textRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        }

        // Metin alanının sağ ve sol kenarlarına yumuşak kaybolma (horizontal fade mask)
        let fadeWidth = 34.0 * sx
        let fadeRectHeight = max(40.0, barY - contentTop - (6.0 * sy))
        let bgOpaque = cardTheme.backgroundUIColor.cgColor
        let bgClear = cardTheme.backgroundUIColor.withAlphaComponent(0.0).cgColor
        if let leftGradient = CGGradient(colorsSpace: colorSpace, colors: [bgOpaque, bgClear] as CFArray, locations: [0.0, 1.0]) {
            context.saveGState()
            context.clip(to: CGRect(x: 0, y: contentTop, width: padX + fadeWidth, height: fadeRectHeight))
            context.drawLinearGradient(
                leftGradient,
                start: CGPoint(x: padX * 0.4, y: contentTop),
                end: CGPoint(x: padX + fadeWidth, y: contentTop),
                options: [.drawsBeforeStartLocation]
            )
            context.restoreGState()
        }
        if let rightGradient = CGGradient(colorsSpace: colorSpace, colors: [bgClear, bgOpaque] as CFArray, locations: [0.0, 1.0]) {
            let rightStart = renderSize.width - padX - fadeWidth
            context.saveGState()
            context.clip(to: CGRect(x: rightStart, y: contentTop, width: fadeWidth + padX, height: fadeRectHeight))
            context.drawLinearGradient(
                rightGradient,
                start: CGPoint(x: rightStart, y: contentTop),
                end: CGPoint(x: renderSize.width - padX * 0.4, y: contentTop),
                options: [.drawsAfterEndLocation]
            )
            context.restoreGState()
        }

        // Alt okuma ilerleme çubuğu (yüzdeye göre canlı dolar)
        let barHeight = max(6.0, 8.0 * sy)
        let barRect = CGRect(x: padX, y: barY, width: contentWidth, height: barHeight)
        cardTheme.secondaryTextUIColor.withAlphaComponent(0.25).setFill()
        UIBezierPath(roundedRect: barRect, cornerRadius: barHeight / 2.0).fill()

        let fillWidth = max(12.0 * sx, barRect.width * CGFloat(progress))
        let fillRect = CGRect(x: barRect.minX, y: barRect.minY, width: fillWidth, height: barRect.height)
        highlightColor.setFill()
        UIBezierPath(roundedRect: fillRect, cornerRadius: barHeight / 2.0).fill()

        // İsim / Tetik Kelime Uyarısı: Parlak dikkat çekici çerçeve
        if isAlertActive {
            let borderWidth = max(6.0, 8.0 * u)
            let borderRect = rect.insetBy(dx: borderWidth / 2.0, dy: borderWidth / 2.0)
            let borderPath = UIBezierPath(roundedRect: borderRect, cornerRadius: 18.0 * u)
            borderPath.lineWidth = borderWidth
            UIColor.systemOrange.setStroke()
            borderPath.stroke()
        }

        return buffer
    }

    private func makeSampleBuffer(from pixelBuffer: CVPixelBuffer) -> CMSampleBuffer? {
        var formatDescription: CMVideoFormatDescription?
        let descStatus = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescriptionOut: &formatDescription
        )
        guard descStatus == noErr, let formatDesc = formatDescription else { return nil }

        var timingInfo = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: .zero,
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?
        let status = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescription: formatDesc,
            sampleTiming: &timingInfo,
            sampleBufferOut: &sampleBuffer
        )
        guard status == noErr, let readyBuffer = sampleBuffer else { return nil }

        if let attachments = CMSampleBufferGetSampleAttachmentsArray(readyBuffer, createIfNecessary: true) {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(
                dict,
                Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                Unmanaged.passUnretained(kCFBooleanTrue).toOpaque()
            )
        }
        return readyBuffer
    }
}

extension PiPMiniCardManager: AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        DispatchQueue.main.async { [weak self] in
            self?.recoverDisplayLayerAndRedraw()
        }
    }

    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        DispatchQueue.main.async { [weak self] in
            self?.isPiPActive = true
            self?.recoverDisplayLayerAndRedraw()
        }
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        DispatchQueue.main.async { [weak self] in self?.isPiPActive = false }
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { [weak self] in
            self?.onRestoreToApp?()
            completionHandler(true)
        }
    }
}

extension PiPMiniCardManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.onTogglePlayPause?()
        }
    }

    func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }

    func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool {
        !(isCurrentlyPlayingProvider?() ?? false)
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {
        DispatchQueue.main.async { [weak self] in
            self?.updateRenderSizeIfNeeded(for: newRenderSize)
            self?.recoverDisplayLayerAndRedraw()
        }
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) {
        let delta = skipInterval.seconds >= 0 ? 5 : -5
        DispatchQueue.main.async { [weak self] in
            self?.onSkipWords?(delta)
            completionHandler()
        }
    }

    func pictureInPictureControllerShouldProhibitBackgroundAudioPlayback(_ pictureInPictureController: AVPictureInPictureController) -> Bool {
        false
    }
}

/// PiP katmanını gerçek 320x130 oranıyla SwiftUI görünüm ağacına bağlayan yardımcı görünüm.
struct PiPHostLayerView: UIViewRepresentable {
    let displayLayer: AVSampleBufferDisplayLayer

    func makeUIView(context: Context) -> PiPHostContainerUIView {
        let view = PiPHostContainerUIView()
        view.attach(displayLayer)
        return view
    }

    func updateUIView(_ uiView: PiPHostContainerUIView, context: Context) {
        uiView.attach(displayLayer)
    }
}

final class PiPHostContainerUIView: UIView {
    private weak var hostedLayer: AVSampleBufferDisplayLayer?

    func attach(_ sampleLayer: AVSampleBufferDisplayLayer) {
        if hostedLayer !== sampleLayer {
            hostedLayer?.removeFromSuperlayer()
            sampleLayer.frame = bounds
            layer.addSublayer(sampleLayer)
            hostedLayer = sampleLayer
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        hostedLayer?.frame = bounds
    }
}
