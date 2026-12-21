import Foundation
import PDFKit
import Vision
import UIKit
import CoreGraphics

/// Metin katmanı olmayan (taranmış fotoğraf) PDF sayfalarını Apple Vision ile cihaz içinde,
/// ücretsiz ve internetsiz olarak metne ve kesin PDF kelime koordinatlarına dönüştürür.
final class VisionOCRService: Sendable {
    struct AdaptiveOCRConfig: Equatable, Sendable {
        let maxDimension: CGFloat
        let baseScale: CGFloat
        let recognitionLevel: VNRequestTextRecognitionLevel
    }

    private static let wordRegex = try? NSRegularExpression(pattern: #"[^\s]+"#, options: [])

    /// Ekstrem+++ termal baskı ve düşük güç modunda bellek/ısı taşmasını önlemek için
    /// OCR çözünürlüğünü ve tanıma seviyesini kademeli olarak uyarlar.
    static func adaptiveConfig(
        thermalState: ProcessInfo.ThermalState,
        isLowPowerMode: Bool
    ) -> AdaptiveOCRConfig {
        switch thermalState {
        case .serious, .critical:
            return AdaptiveOCRConfig(maxDimension: 1280.0, baseScale: 1.35, recognitionLevel: .fast)
        case .fair:
            return AdaptiveOCRConfig(maxDimension: 1500.0, baseScale: 1.60, recognitionLevel: .accurate)
        case .nominal:
            if isLowPowerMode {
                return AdaptiveOCRConfig(maxDimension: 1500.0, baseScale: 1.60, recognitionLevel: .accurate)
            }
            return AdaptiveOCRConfig(maxDimension: 2000.0, baseScale: 2.0, recognitionLevel: .accurate)
        @unknown default:
            return AdaptiveOCRConfig(maxDimension: 1500.0, baseScale: 1.60, recognitionLevel: .accurate)
        }
    }

    static func normalizedRecognitionLanguages(for localeIdentifier: String) -> [String] {
        let primary = localeIdentifier.replacingOccurrences(of: "_", with: "-")
        var seen: Set<String> = []
        var result: [String] = []
        for lang in [primary, "tr-TR", "en-US"] where !lang.isEmpty {
            let key = lang.lowercased()
            if seen.insert(key).inserted {
                result.append(lang)
            }
        }
        return result
    }

    func extractTokens(
        from page: PDFPage,
        pageIndex: Int,
        startingIndex: Int,
        startingSentenceIndex: Int = 0,
        localeIdentifier: String
    ) -> (tokens: [WordToken], sentences: [String]) {
        autoreleasepool {
            let mediaBox = page.bounds(for: .mediaBox)
            guard mediaBox.width > 0, mediaBox.height > 0 else { return ([], []) }

            let config = Self.adaptiveConfig(
                thermalState: ProcessInfo.processInfo.thermalState,
                isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled
            )
            let scale = min(config.baseScale, config.maxDimension / max(mediaBox.width, mediaBox.height))
            let targetSize = CGSize(
                width: max(1, (mediaBox.width * scale).rounded()),
                height: max(1, (mediaBox.height * scale).rounded())
            )

            let rendererFormat = UIGraphicsImageRendererFormat()
            rendererFormat.preferredRange = .standard
            rendererFormat.scale = 1.0
            rendererFormat.opaque = true

            let image = UIGraphicsImageRenderer(size: targetSize, format: rendererFormat).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: targetSize))

                let cgCtx = ctx.cgContext
                cgCtx.saveGState()
                cgCtx.translateBy(x: 0, y: targetSize.height)
                cgCtx.scaleBy(x: scale, y: -scale)
                cgCtx.translateBy(x: -mediaBox.origin.x, y: -mediaBox.origin.y)
                page.draw(with: .mediaBox, to: cgCtx)
                cgCtx.restoreGState()
            }

            guard let cgImage = image.cgImage else { return ([], []) }

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = config.recognitionLevel
            request.usesLanguageCorrection = true
            request.recognitionLanguages = Self.normalizedRecognitionLanguages(for: localeIdentifier)

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return ([], [])
            }

            guard let observations = request.results, !observations.isEmpty else {
                return ([], [])
            }

            // Yukarıdan aşağıya, aynı satırda soldan sağa okuma sırası
            let sortedObs = observations.sorted { a, b in
                let yDiff = abs(a.boundingBox.midY - b.boundingBox.midY)
                if yDiff > 0.015 {
                    return a.boundingBox.midY > b.boundingBox.midY
                }
                return a.boundingBox.minX < b.boundingBox.minX
            }

            var pageTokens: [WordToken] = []
            var pageSentences: [String] = []
            var nextIdx = startingIndex

            for obs in sortedObs {
                guard let candidate = obs.topCandidates(1).first else { continue }
                let lineText = candidate.string
                let nsLine = lineText as NSString
                let fullRange = NSRange(location: 0, length: nsLine.length)
                guard let matches = Self.wordRegex?.matches(in: lineText, options: [], range: fullRange) else {
                    continue
                }
                let lineSentenceIdx = startingSentenceIndex + pageSentences.count
                pageSentences.append(String(lineText.prefix(180)))

                for match in matches {
                    let wordRaw = nsLine.substring(with: match.range)
                    let normalized = TextNormalizer.normalizeWord(wordRaw, localeIdentifier: localeIdentifier)
                    guard !normalized.isEmpty else { continue }

                    var normRect = obs.boundingBox
                    if let swiftRange = Range(match.range, in: lineText),
                       let boxObs = try? candidate.boundingBox(for: swiftRange) {
                        normRect = boxObs.boundingBox
                    }

                    // Vision ve PDFKit ikisi de sol-alt köşe koordinatlıdır; birebir eşleşir
                    let pdfRect = CGRect(
                        x: mediaBox.origin.x + normRect.origin.x * mediaBox.width,
                        y: mediaBox.origin.y + normRect.origin.y * mediaBox.height,
                        width: normRect.width * mediaBox.width,
                        height: normRect.height * mediaBox.height
                    )

                    let token = WordToken(
                        id: nextIdx,
                        index: nextIdx,
                        pageIndex: pageIndex,
                        rawText: wordRaw,
                        normalizedText: normalized,
                        bounds: pdfRect,
                        sentenceIndex: lineSentenceIdx
                    )
                    pageTokens.append(token)
                    nextIdx += 1
                }
            }

            return (pageTokens, pageSentences)
        }
    }
}
