import Foundation

/// Mikrofon açmadan eşleştirme motorunu, kelime atlamayı ve sayfa geçişlerini doğrulayan bağımsız simülatör servisi.
@MainActor
final class ReadingSimulatorService {
    nonisolated static let isDemoMode = true
    private var timer: Timer?
    private(set) var isSimulating: Bool = false

    func start(
        tokens: [WordToken],
        startIndex: Int,
        wpm: Double,
        skipWords: Bool,
        onTranscript: @escaping (String) -> Void,
        onCompleted: @escaping () -> Void
    ) {
        stop()
        guard !tokens.isEmpty else { return }

        isSimulating = true
        let interval = max(0.15, 60.0 / max(60.0, wpm))
        var simCursor = max(0, min(startIndex, tokens.count - 1))
        var rollingBuffer: [String] = []

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isSimulating else { return }
                if simCursor >= tokens.count {
                    self.stop()
                    onCompleted()
                    return
                }
                if skipWords && simCursor > 0 && simCursor % 9 == 0 && simCursor + 1 < tokens.count {
                    simCursor += 1
                }
                rollingBuffer.append(tokens[simCursor].rawText)
                if rollingBuffer.count > 6 {
                    rollingBuffer.removeFirst()
                }
                onTranscript(rollingBuffer.joined(separator: " "))
                simCursor += 1
            }
        }
        if let timer = timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isSimulating = false
    }
}
