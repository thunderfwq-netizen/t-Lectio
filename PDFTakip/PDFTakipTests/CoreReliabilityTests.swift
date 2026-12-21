import XCTest
import AVFAudio
import CoreGraphics
@testable import PDFTakip

final class CoreReliabilityTests: XCTestCase {

    // MARK: - 1. FocusChunk Sayfa Başlıklarının Korunması
    func testFocusChunksPreserveEveryPageHeader() {
        var tokens: [WordToken] = []
        // Sayfa 0: 10 kelime, Sayfa 1: 10 kelime, Sayfa 2: 55 kelime
        let distribution = [(0, 10), (1, 10), (2, 55)]
        var idx = 0
        for (page, count) in distribution {
            for _ in 0..<count {
                tokens.append(
                    WordToken(
                        id: idx,
                        index: idx,
                        pageIndex: page,
                        rawText: "kelime\(idx)",
                        normalizedText: "kelime\(idx)",
                        bounds: .zero,
                        sentenceIndex: -1
                    )
                )
                idx += 1
            }
        }

        let doc = ExtractedPDFDocument(
            documentID: "test-doc",
            fileName: "test.pdf",
            localURL: URL(fileURLWithPath: "/tmp/test.pdf"),
            pageCount: 3,
            tokens: tokens
        )

        let headerPages = doc.focusChunks.filter(\.showPageHeader).map(\.pageNumber)
        XCTAssertEqual(headerPages, [1, 2, 3], "Her sayfanın başlığı FocusChunk listesinde görünmeli")
        XCTAssertEqual(doc.focusChunks.count, 4, "Sayfa 3 (55 kelime) 48 + 7 olarak 2 bloğa bölünmeli")
        XCTAssertEqual(doc.chunkID(forWordIndex: 0), 0)
        XCTAssertEqual(doc.chunkID(forWordIndex: 10), 1, "Sayfa 2 başındaki 10. kelime chunk 1 içinde olmalı")
        XCTAssertEqual(doc.chunkID(forWordIndex: 20), 2)
        XCTAssertEqual(doc.chunkID(forWordIndex: 70), 3)
    }

    // MARK: - 2. AppSettings Eski / Eksik JSON Uyumluluğu
    func testAppSettingsBackwardCompatibleDecoding() throws {
        let emptyJSON = Data("{}".utf8)
        let decodedEmpty = try JSONDecoder().decode(AppSettings.self, from: emptyJSON)
        XCTAssertEqual(decodedEmpty, AppSettings(), "Boş JSON varsayılan ayarlarla decode edilmeli")

        let partialJSON = Data(#"{"theme":"Koyu","lookaheadWindowSize":12}"#.utf8)
        let decodedPartial = try JSONDecoder().decode(AppSettings.self, from: partialJSON)
        XCTAssertEqual(decodedPartial.theme, .dark)
        XCTAssertEqual(decodedPartial.lookaheadWindowSize, 12)
        XCTAssertEqual(decodedPartial.sttEngine, .appleAnalyzer)
    }

    // MARK: - 3. ClassroomAudioProcessor NaN / Inf Koruması
    func testClassroomAudioProcessorNaNAndInfSafety() throws {
        let processor = ClassroomAudioProcessor()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 256))
        buffer.frameLength = 256

        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        for i in 0..<256 {
            samples[i] = (i == 10) ? .nan : ((i == 20) ? .infinity : 0.02 * sinf(Float(i) * 0.1))
        }

        let level1 = processor.processInPlace(buffer, sampleRate: 48_000, profile: .ultraDistant)
        XCTAssertTrue(level1.isFinite, "NaN/Inf girişinde seviye sonlu kalmalı")
        for i in 0..<256 {
            XCTAssertTrue(samples[i].isFinite, "Çıkış örneği \(i) NaN/Inf olmamalı")
        }

        // Sonraki temiz tamponda filtrelerin zehirlenmemiş olması gerekir
        for i in 0..<256 {
            samples[i] = 0.015 * sinf(Float(i) * 0.2)
        }
        let level2 = processor.processInPlace(buffer, sampleRate: 48_000, profile: .ultraDistant)
        XCTAssertTrue(level2.isFinite && level2 > 0.0, "Filtre sıfırlandıktan sonra normal sesi işlemeye devam etmeli")
    }

    func testClassroomAudioProcessorCloseRangeNaNAndInfSafety() throws {
        let processor = ClassroomAudioProcessor()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 128))
        buffer.frameLength = 128

        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        for i in 0..<128 {
            samples[i] = (i == 5) ? .nan : ((i == 15) ? -.infinity : 0.05 * sinf(Float(i) * 0.1))
        }

        let level = processor.processInPlace(buffer, sampleRate: 48_000, profile: .closeRange)
        XCTAssertTrue(level.isFinite && level >= 0.0 && level <= 1.0, "Yakın mesafe profilinde NaN/Inf seviyesi [0, 1] aralığında sonlu olmalı")
        for i in 0..<128 {
            XCTAssertTrue(samples[i].isFinite, "Yakın mesafe çıkış örneği \(i) NaN/Inf olmamalı")
        }
    }

    // MARK: - 4. ClassroomAudioProcessor Uzak Ses Kazancı ve Tanh Sınırlama
    func testClassroomAudioProcessorUltraDistantGainAndLimiter() throws {
        let processor = ClassroomAudioProcessor()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 512))
        buffer.frameLength = 512

        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        // Çok yüksek yakın ses -> tanh sınırlayıcı [-1, 1] aralığında tutmalı
        for i in 0..<512 {
            samples[i] = 0.95 * sinf(Float(i) * 0.15)
        }
        let level = processor.processInPlace(buffer, sampleRate: 48_000, profile: .ultraDistant)
        XCTAssertLessThanOrEqual(level, 1.0)
        for i in 0..<512 {
            XCTAssertLessThanOrEqual(abs(samples[i]), 1.0, "tanh sınırlayıcı taşmayı önlemeli")
        }
    }

    // MARK: - Kütüphane Teması ve Resmi Profil Etiketleri
    func testLibraryThemeAndOfficialProfileDisplayNames() throws {
        let legacyJSON = #"{"theme":"Açık"}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.libraryTheme, .light, "Eski JSON'da kütüphane teması varsayılan Açık olmalı")
        XCTAssertTrue(decoded.autoScrollPDF, "PDF otomatik kaydırma varsayılan açık olmalı")
        XCTAssertEqual(decoded.autoScrollBehavior, .comfortable)
        XCTAssertEqual(decoded.autoZoomBehavior, .preserveUser)
        XCTAssertEqual(decoded.autoScrollSmoothness, .balanced)
        XCTAssertEqual(HighlightColorOption.red.rawValue, "Kırmızı")

        let darkJSON = #"{"libraryTheme":"Koyu","highlightColor":"Kırmızı","autoScrollPDF":false}"#.data(using: .utf8)!
        let decodedDark = try JSONDecoder().decode(AppSettings.self, from: darkJSON)
        XCTAssertEqual(decodedDark.libraryTheme, .dark)
        XCTAssertEqual(LibraryThemeMode.allCases, [.light, .dark, .sepia])
        XCTAssertEqual(decodedDark.highlightColor, .red)
        XCTAssertFalse(decodedDark.autoScrollPDF)

        XCTAssertEqual(SpeechToleranceProfile.standard.displayName, "Standart")
        XCTAssertEqual(SpeechToleranceProfile.articulatory.displayName, "Uyarlanabilir")
        XCTAssertEqual(SpeechToleranceProfile.maximum.displayName, "Yüksek Tolerans")
        XCTAssertEqual(ClassroomSensitivityProfile.ultraDistant.displayName, "Yüksek Hassasiyet (Uzak)")
    }

    func testSentenceIndexDeduplicationAndLazyFallback() {
        let sharedSentence = "Yapay zeka destekli okuma motoru bellegi korur."
        let t0 = WordToken(id: 0, index: 0, pageIndex: 0, rawText: "Yapay", normalizedText: "yapay", bounds: .zero, sentenceIndex: 0)
        let t1 = WordToken(id: 1, index: 1, pageIndex: 0, rawText: "zeka", normalizedText: "zeka", bounds: .zero, sentenceIndex: 0)
        let t2 = WordToken(id: 2, index: 2, pageIndex: 0, rawText: "motoru", normalizedText: "motoru", bounds: .zero, sentenceIndex: -1)
        let doc = ExtractedPDFDocument(
            documentID: "s9-dedup",
            fileName: "kitap.pdf",
            localURL: URL(fileURLWithPath: "/tmp/kitap.pdf"),
            pageCount: 2,
            tokens: [t0, t1, t2],
            sentences: [sharedSentence],
            failedOCRPages: [1]
        )

        XCTAssertEqual(doc.sentenceContext(for: t0), sharedSentence)
        XCTAssertEqual(doc.sentenceContext(for: t1), sharedSentence)
        XCTAssertEqual(doc.sentenceContext(for: t2), "Yapay zeka motoru")

        let updated = doc.addingManualText("Ikinci sayfa manuel eklendi", forPageIndex: 1, localeIdentifier: "tr-TR")
        XCTAssertEqual(updated.sentences.count, 2)
        XCTAssertTrue(updated.failedOCRPages.isEmpty)
        if let manualTok = updated.tokens.first(where: { $0.pageIndex == 1 }) {
            XCTAssertTrue(updated.sentenceContext(for: manualTok).contains("Ikinci sayfa"))
        } else {
            XCTFail("Manuel sayfa tokeni eklenemedi")
        }
    }

    func testMatcherSimilarityCacheAndLatencyTelemetry() {
        let engine = WordMatcherEngine()
        let words = ["yapay", "zeka", "destekli", "gercek", "zamanli", "okuma", "motoru"]
        let tokens = words.enumerated().map { idx, w in
            WordToken(id: idx, index: idx, pageIndex: 0, rawText: w, normalizedText: w, bounds: .zero, sentenceIndex: 0)
        }
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 8, localeIdentifier: "tr_TR")
        let u1 = engine.processTranscript("yapay zeka destekli")
        XCTAssertNotNil(u1)
        XCTAssertGreaterThanOrEqual(engine.lastMatchLatencyMs, 0.0)
        XCTAssertGreaterThan(engine.rollingMatchConfidence, 0.5)
    }

    func testEbbinghausRetentionDecayMonotonic() {
        let now = Date()
        let fresh = WordBehaviorMetric(
            id: "melankoli", displayWord: "melankoli", documentID: "d1",
            pageNumber: 1, wordIndex: 0, skipCount: 1, lowConfidenceCount: 0,
            lookupCount: 1, reviewStage: 1, nextReviewDate: now, lastSeenAt: now
        )
        var stale = fresh
        stale.lastSeenAt = now.addingTimeInterval(-86_400 * 5)
        XCTAssertGreaterThan(
            LearningIntelligenceStore.retentionStrengthPercent(for: fresh, now: now),
            LearningIntelligenceStore.retentionStrengthPercent(for: stale, now: now)
        )
    }

    func testWordMatcherTrimTransientCachesPreservesTrackingState() {
        let engine = WordMatcherEngine()
        let tokens = ["merhaba", "dunya", "kitap", "okuma"].enumerated().map { idx, word in
            WordToken(id: idx, index: idx, pageIndex: 0, rawText: word, normalizedText: word, bounds: .zero, sentenceIndex: 0)
        }
        engine.configure(tokens: tokens, startIndex: 0, lookaheadWindow: 8, localeIdentifier: "tr_TR")
        let first = engine.processTranscript("merhaba dunya")
        XCTAssertEqual(first?.newWordIndex, 1)
        engine.trimTransientCaches()
        let second = engine.processTranscript("merhaba dunya kitap")
        XCTAssertEqual(second?.newWordIndex, 2)
    }
}
