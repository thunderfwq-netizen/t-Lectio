import Foundation
import PDFKit
import Vision
import UIKit
import CoreGraphics

/// Metin katmanı olmayan (taranmış fotoğraf) PDF sayfalarını Apple Vision ile cihaz içinde,
/// ücretsiz ve internetsiz olarak metne ve kesin PDF kelime koordinatlarına dönüştürür.
final class VisionOCRService: Sendable {
    private static let wordRegex = try? NSRegularExpression(pattern: #"[^\s]+"#, options: [])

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

            // Bellek dostu 2x çözünürlük (en fazla 2000px kenar)
            let maxDim: CGFloat = 2000.0
            let baseScale: CGFloat = 2.0
            let scale = min(baseScale, maxDim / max(mediaBox.width, mediaBox.height))
            let targetSize = CGSize(
                width: max(1, (mediaBox.width * scale).rounded()),
                height: max(1, (mediaBox.height * scale).rounded())
            )

            let rendererFormat = UIGraphicsImageRendererFormat()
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
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = [localeIdentifier, "tr-TR", "en-US"]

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
