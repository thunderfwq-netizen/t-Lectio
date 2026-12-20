import SwiftUI
import UIKit
import Darwin

/// Yalnızca gizli StealthDiagnosticsHUD üzerinden erişilebilen fiziksel iPhone
/// performans, eşleştirme doğruluğu ve PDF çıkarma kıyaslama (benchmark) paneli.
/// Sonuçları Wiki'ye doğrudan eklenebilecek Markdown raporu olarak panoya kopyalar.
struct StealthDeviceBenchmarkSheet: View {
    var viewModel: ReaderViewModel
    var monitor: LiveDiagnosticsMonitor
    @Environment(\.dismiss) private var dismiss

    @State private var isRunning: Bool = false
    @State private var results: [BenchmarkItem] = []
    @State private var markdownReport: String = ""
    @State private var copied: Bool = false

    struct BenchmarkItem: Identifiable {
        let id = UUID()
        let title: String
        let metric: String
        let passed: Bool
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Self.deviceModelIdentifier())
                                .font(.headline.monospaced())
                            Text("iOS \(UIDevice.current.systemVersion) · \(Int(ProcessInfo.processInfo.physicalMemory / 1_073_741_824)) GB RAM · \(UIScreen.main.maximumFramesPerSecond) Hz")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            runAllDeviceBenchmarks()
                        } label: {
                            Label(isRunning ? "Çalışıyor..." : "Testleri Başlat", systemImage: "play.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isRunning)
                    }
                } header: {
                    Text("Fiziksel Cihaz Profili")
                }

                if !results.isEmpty {
                    Section {
                        ForEach(results) { item in
                            HStack(spacing: 10) {
                                Image(systemName: item.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                    .foregroundStyle(item.passed ? .green : .orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.medium))
                                    Text(item.metric)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("Ölçüm Sonuçları")
                    }

                    Section {
                        Button {
                            UIPasteboard.general.string = markdownReport
                            copied = true
                            if viewModel.settings.hapticsEnabled {
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                copied = false
                            }
                        } label: {
                            Label(
                                copied ? "Wiki Raporu Panoya Kopyalandı" : "Wiki Markdown Raporunu Kopyala",
                                systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc.fill"
                            )
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(copied ? .green : .accentColor)
                    } footer: {
                        Text("Kopyalanan Markdown raporu hiçbir kişisel PDF içeriği veya API anahtarı içermez; yalnızca anonim cihaz/performans metriklerini taşır.")
                    }
                }
            }
            .navigationTitle("Gizli Cihaz Test Paketi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    private func runAllDeviceBenchmarks() {
        isRunning = true
        copied = false
        results = []

        let activeEngine = viewModel.settings.sttEngine.rawValue
        let activeMem = monitor.currentMemoryMB
        let peakMem = monitor.peakMemoryMB
        let fps = monitor.currentFPS
        let hitches = monitor.hitchCount
        let thermal = monitor.thermalLabel
        let lowPower = monitor.isLowPowerMode
        let uiLatency = viewModel.averagePipelineLatencyMs
        let modelID = Self.deviceModelIdentifier()
        let iosVer = UIDevice.current.systemVersion
        let maxHz = UIScreen.main.maximumFramesPerSecond

        Task.detached(priority: .userInitiated) {
            var items: [BenchmarkItem] = []

            // 1. 500 Kelimelik Sıralı Eşleştirme Hız Testi (Ort + P95 ms)
            let baseWords = ["türkiye", "cumhuriyeti", "anayasa", "hukuku", "algoritma", "performans", "senkronizasyon", "mikrofon", "paragraf", "teknoloji"]
            let seqWords = (0..<500).map { "\(baseWords[$0 % baseWords.count])\($0 / 10)" }
            let seqTokens = Self.makeTokens(seqWords)
            let seqEngine = WordMatcherEngine()
            seqEngine.configure(tokens: seqTokens, startIndex: 0, lookaheadWindow: 8, classroomMode: true, wideResyncEnabled: true, localeIdentifier: "tr_TR")

            var latencies: [Double] = []
            latencies.reserveCapacity(seqWords.count)
            var matchedSeq = 0
            for (idx, word) in seqWords.enumerated() {
                let t0 = CFAbsoluteTimeGetCurrent()
                let u = seqEngine.processTranscript(word, isFinal: true)
                let dtMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
                latencies.append(dtMs)
                if u?.newWordIndex == idx { matchedSeq += 1 }
            }
            let sortedLat = latencies.sorted()
            let avgMs = latencies.reduce(0, +) / Double(max(1, latencies.count))
            let p95Ms = sortedLat[min(sortedLat.count - 1, Int(Double(sortedLat.count) * 0.95))]
            items.append(BenchmarkItem(
                title: "500 Kelime Sıralı Eşleştirme",
                metric: String(format: "%d/500 · Ort %.3f ms · P95 %.3f ms", matchedSeq, avgMs, p95Ms),
                passed: matchedSeq >= 490
            ))

            // 2. 22 Bozuk / Gürültülü / TR-EN Karışık Telaffuz Testi
            let noisyPairs: [(String, String)] = [
                ("karakter", "garakder"), ("program", "pragram"), ("algoritma", "algortima"),
                ("fonksiyon", "funksiyon"), ("entegrasyon", "entegresyon"), ("demokrasi", "demokrati"),
                ("anayasa", "anayasaa"), ("paragraf", "paragrafi"), ("teknoloji", "teknoloci"),
                ("biyoloji", "biyolozi"), ("mikrofon", "mikrofun"), ("performans", "perfomans"),
                ("optimizasyon", "optimizasyun"), ("senkronizasyon", "senkronizasyun"),
                ("dokümantasyon", "dokumantasyon"), ("transkript", "transkrip"),
                ("veritabanı", "veritabani"), ("architecture", "arkitekcur"),
                ("framework", "fremwork"), ("benchmark", "bencmark"),
                ("streaming", "striming"), ("asenkron", "asenkrn")
            ]
            let noisyDoc = noisyPairs.flatMap { ["bu", $0.0, "kavramı"] }
            let noisyEngine = WordMatcherEngine()
            noisyEngine.configure(tokens: Self.makeTokens(noisyDoc), startIndex: 0, lookaheadWindow: 8, classroomMode: true, wideResyncEnabled: true, speechTolerance: .maximum, localeIdentifier: "tr_TR")
            var noisyHits = 0
            for (i, pair) in noisyPairs.enumerated() {
                let targetIdx = i * 3 + 1
                noisyEngine.jump(to: targetIdx)
                if noisyEngine.processTranscript(pair.1, isFinal: true)?.newWordIndex == targetIdx {
                    noisyHits += 1
                }
            }
            items.append(BenchmarkItem(
                title: "22 Bozuk / Aksanlı / TR-EN Testi",
                metric: "\(noisyHits)/\(noisyPairs.count) yakalandı (Maksimum Tolerans)",
                passed: noisyHits >= 18
            ))

            // 3. Kısmi (isFinal: false) Koruma + 45 sn Sessizlik Dönüş Testi
            let guardWords = ["birinci", "bölümde", "ekonomi", "tarihi", "ele", "alınmıştır", "ikinci", "bölümde", "sanayi", "devrimi", "etkileri", "anlatılmaktadır"]
            let guardEngine = WordMatcherEngine()
            guardEngine.configure(tokens: Self.makeTokens(guardWords), startIndex: 0, lookaheadWindow: 8, classroomMode: true, wideResyncEnabled: true, localeIdentifier: "tr_TR")
            let tBase = Date()
            _ = guardEngine.processTranscript("birinci bölümde", isFinal: true, now: tBase)
            let partialBlocked = guardEngine.processTranscript("tamamen alakasiz sinif konusmasi", isFinal: false, now: tBase.addingTimeInterval(15.0)) == nil
                && guardEngine.trackingState == .tracking
            _ = guardEngine.processTranscript("arkadaşlar yarınki sınav salonu değişti", isFinal: true, now: tBase.addingTimeInterval(45.0))
            let wentOffText = (guardEngine.trackingState == .offTextSpeech)
            let recovered = guardEngine.processTranscript("ikinci bölümde sanayi devrimi", isFinal: true, now: tBase.addingTimeInterval(47.0)) != nil
                && guardEngine.trackingState == .tracking
            let guardOK = partialBlocked && wentOffText && recovered
            items.append(BenchmarkItem(
                title: "isFinal Koruması & 45 sn Sessizlik Dönüşü",
                metric: guardOK ? "GEÇTİ (Kısmi engel + Off-Text + Dönüş OK)" : "KISMİ BAŞARISIZ",
                passed: guardOK
            ))

            // 4. 10 Sayfalık Gerçek PDFKit Çıkarma & Bellek Testi
            let memBefore = LiveDiagnosticsMonitor.currentPhysicalMemoryMB()
            let tPDF0 = CFAbsoluteTimeGetCurrent()
            var pdfTokensCount = 0
            var pdfOK = false
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("tlectio-bench-\(UUID().uuidString).pdf")
            defer { try? FileManager.default.removeItem(at: tempURL) }
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
            let data = renderer.pdfData { ctx in
                let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14)]
                let paragraph = "Türkiye Cumhuriyeti anayasası, modern yazılım mühendisliği, gerçek zamanlı ses işleme ve yüksek doğruluklu PDF kelime takibi kıyaslama metni. "
                let pageText = String(repeating: paragraph, count: 8)
                for _ in 0..<10 {
                    ctx.beginPage()
                    pageText.draw(in: CGRect(x: 36, y: 48, width: 540, height: 690), withAttributes: attrs)
                }
            }
            if (try? data.write(to: tempURL)) != nil {
                let extractor = PDFExtractor()
                if let extracted = try? extractor.extractFromLocalURL(tempURL, documentID: "bench-10p", fileName: "bench.pdf", localeIdentifier: "tr_TR") {
                    pdfTokensCount = extracted.tokens.count
                    pdfOK = (extracted.pageCount == 10 && pdfTokensCount >= 500)
                }
            }
            let pdfMs = (CFAbsoluteTimeGetCurrent() - tPDF0) * 1000.0
            let memDelta = max(0, LiveDiagnosticsMonitor.currentPhysicalMemoryMB() - memBefore)
            items.append(BenchmarkItem(
                title: "10 Sayfa PDFKit Çıkarma & Bellek",
                metric: String(format: "%d kelime · %.1f ms · +%.1f MB", pdfTokensCount, pdfMs, memDelta),
                passed: pdfOK
            ))

            // 5. Markdown Rapor Oluştur
            let dateStr = ISO8601DateFormatter().string(from: Date())
            var md = """
            ### t'Lectio Fiziksel Cihaz Benchmark Raporu
            - **Tarih (UTC):** \(dateStr)
            - **Cihaz:** `\(modelID)` · **iOS:** `\(iosVer)` · **Ekran:** `\(maxHz) Hz`
            - **Aktif Motor:** `\(activeEngine)` · **Termal:** `\(thermal)`\(lowPower ? " (Düşük Güç)" : "")
            - **Canlı Telemetri:** RAM `\(String(format: "%.1f", activeMem)) MB` (Pik `\(String(format: "%.1f", peakMem)) MB`) · `\(fps) FPS` (Hitch: `\(hitches)`) · UI Gecikme: `\(String(format: "%.2f", uiLatency)) ms`

            | Test | Ölçülen Sonuç | Durum |
            |------|---------------|-------|
            """
            for item in items {
                md += "\n| \(item.title) | \(item.metric) | \(item.passed ? "✅ GEÇTİ" : "⚠️ KONTROL") |"
            }

            await MainActor.run {
                self.results = items
                self.markdownReport = md
                self.isRunning = false
            }
        }
    }

    private nonisolated static func makeTokens(_ words: [String]) -> [WordToken] {
        words.enumerated().map { idx, raw in
            WordToken(
                id: idx,
                index: idx,
                pageIndex: idx / 100,
                rawText: raw,
                normalizedText: TextNormalizer.normalizeWord(raw, localeIdentifier: "tr_TR"),
                bounds: CGRect(x: 0, y: 0, width: 40, height: 14),
                sentenceIndex: idx / 12
            )
        }
    }

    private static func deviceModelIdentifier() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let mirror = Mirror(reflecting: sysinfo.machine)
        let identifier = mirror.children.reduce(into: "") { acc, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            acc.append(Character(UnicodeScalar(UInt8(value))))
        }
        return identifier.isEmpty ? UIDevice.current.model : identifier
    }
}
