import SwiftUI
import UIKit

/// iOS 16+ Native Layout protokolü ile yüksek performanslı kelime sarma (FlowLayout).
struct WordFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let fallbackWidth = (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen.bounds.width ?? 393) - 32
        let maxWidth = proposal.width ?? fallbackWidth
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth && currentX > 0 {
                currentX = 0
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: maxWidth, height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// Göz yormayan büyük puntolu akıcı okuma (Odak) görünümü.
/// Kelimeye dokunarak atlama ve uzun basarak Kelime Defterine kaydetme destekler.
struct FocusWordCell: View, Equatable {
    let text: String
    let isActive: Bool
    let isPast: Bool
    let theme: ReaderTheme
    let highlightColor: Color
    let highlightStyle: HighlightStyleOption
    let fontDesign: FocusFontDesign
    let fontSize: Double
    let dimPastWords: Bool
    var isSpotlighted: Bool = false

    static func == (lhs: FocusWordCell, rhs: FocusWordCell) -> Bool {
        lhs.isActive == rhs.isActive &&
        lhs.isPast == rhs.isPast &&
        lhs.theme == rhs.theme &&
        lhs.highlightStyle == rhs.highlightStyle &&
        lhs.fontDesign == rhs.fontDesign &&
        lhs.fontSize == rhs.fontSize &&
        lhs.dimPastWords == rhs.dimPastWords &&
        lhs.isSpotlighted == rhs.isSpotlighted &&
        lhs.text == rhs.text
    }

    var body: some View {
        let textColor: Color = {
            if isActive {
                return highlightStyle == .filled ? .black : theme.primaryTextColor
            }
            return (isPast && dimPastWords) ? theme.secondaryTextColor : theme.primaryTextColor
        }()

        Text(text)
            .font(.system(size: fontSize, weight: isActive ? .bold : .regular, design: fontDesign.swiftUIDesign))
            .foregroundStyle(textColor)
            .padding(.horizontal, isActive ? 6 : 2)
            .padding(.vertical, 2)
            .background(
                Group {
                    if isActive {
                        switch highlightStyle {
                        case .filled:
                            RoundedRectangle(cornerRadius: 6).fill(highlightColor)
                        case .bordered:
                            RoundedRectangle(cornerRadius: 6).stroke(highlightColor, lineWidth: 2.5)
                        case .underline:
                            VStack {
                                Spacer()
                                Capsule().fill(highlightColor).frame(height: 4)
                            }
                        }
                    }
                }
            )
            .overlay(
                Group {
                    if isActive && isSpotlighted {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.orange, lineWidth: 3)
                            .padding(-3)
                    }
                }
            )
            .scaleEffect(isActive && isSpotlighted ? 1.12 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isSpotlighted)
    }
}

struct FocusReaderView: View {
    let chunks: [FocusChunk]
    let chunkIDForWord: (Int) -> Int
    let activeWordIndex: Int
    let theme: ReaderTheme
    let highlightColor: Color
    let highlightStyle: HighlightStyleOption
    let fontDesign: FocusFontDesign
    let fontSize: Double
    let lineSpacing: Double
    let dimPastWords: Bool
    var spotlightFlashToken: Int = 0
    var bottomContentInset: CGFloat = 140
    let onTapWord: (Int) -> Void
    let onLongPressWord: (WordToken) -> Void

    @State private var isAutoScrollPaused: Bool = false
    @State private var isSpotlightFlashing: Bool = false

    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(chunks) { chunk in
                        VStack(alignment: .leading, spacing: 8) {
                            if chunk.showPageHeader {
                                Text("Sayfa \(chunk.pageNumber)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .padding(.top, 4)
                            }

                            WordFlowLayout(horizontalSpacing: 6, verticalSpacing: CGFloat(lineSpacing)) {
                                ForEach(chunk.tokens) { token in
                                    FocusWordCell(
                                        text: token.rawText,
                                        isActive: token.index == activeWordIndex,
                                        isPast: token.index < activeWordIndex,
                                        theme: theme,
                                        highlightColor: highlightColor,
                                        highlightStyle: highlightStyle,
                                        fontDesign: fontDesign,
                                        fontSize: fontSize,
                                        dimPastWords: dimPastWords,
                                        isSpotlighted: isSpotlightFlashing
                                    )
                                    .equatable()
                                    .id(token.index)
                                    .onTapGesture {
                                        isAutoScrollPaused = false
                                        onTapWord(token.index)
                                    }
                                    .onLongPressGesture(minimumDuration: 0.45) {
                                        onLongPressWord(token)
                                    }
                                }
                            }
                        }
                        .id("chunk_\(chunk.id)")
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 20)
                .padding(.bottom, bottomContentInset)
            }
            .background(theme.backgroundColor)
            .simultaneousGesture(
                DragGesture(minimumDistance: 18)
                    .onChanged { _ in
                        if !isAutoScrollPaused {
                            isAutoScrollPaused = true
                        }
                    }
            )
            .onChange(of: spotlightFlashToken) { _, _ in
                isAutoScrollPaused = false
                isSpotlightFlashing = true
                scrollToExactWord(proxy: proxy, wordIndex: activeWordIndex, animated: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    isSpotlightFlashing = false
                }
            }
            .onChange(of: activeWordIndex) { _, newIndex in
                if !isAutoScrollPaused {
                    scrollToExactWord(proxy: proxy, wordIndex: newIndex, animated: true)
                }
            }
            .onAppear {
                isAutoScrollPaused = false
                scrollToExactWord(proxy: proxy, wordIndex: activeWordIndex, animated: false)
            }

                if isAutoScrollPaused {
                    Button {
                        isAutoScrollPaused = false
                        scrollToExactWord(proxy: proxy, wordIndex: activeWordIndex, animated: true)
                    } label: {
                        Label("Aktif Kelimeye Dön", systemImage: "scope")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.accentColor)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
                    }
                    .padding(.trailing, 16)
                    .padding(.bottom, max(16, bottomContentInset - 8))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(.easeInOut(duration: 0.18), value: isAutoScrollPaused)
        }
    }

    /// LazyVStack içinde 110. sayfa gibi uzak konumlara anında ve hatasız atlamak için
    /// önce üst blok ID'sine (chunk), hemen ardından tam kelime ID'sine kaydırır.
    private func scrollToExactWord(proxy: ScrollViewProxy, wordIndex: Int, animated: Bool) {
        let targetChunkID = chunkIDForWord(wordIndex)
        if animated {
            withAnimation(.easeOut(duration: 0.14)) {
                proxy.scrollTo("chunk_\(targetChunkID)", anchor: .center)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.12)) {
                    proxy.scrollTo(wordIndex, anchor: .center)
                }
            }
        } else {
            proxy.scrollTo("chunk_\(targetChunkID)", anchor: .center)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                proxy.scrollTo("chunk_\(targetChunkID)", anchor: .center)
                proxy.scrollTo(wordIndex, anchor: .center)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                if !isAutoScrollPaused {
                    proxy.scrollTo(wordIndex, anchor: .center)
                }
            }
        }
    }
}
