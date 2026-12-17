import Foundation
import UIKit

enum SpeechTrackingState: Equatable {
    case tracking
    case recoveringFromStall
    case offTextSpeech
}

/// Konuşma tanıma kaynağını ayırt ederek sağlayıcıya özel revizyon/tekrar koruması sağlar.
enum TranscriptSource: String, Equatable {
    case deepgram
    case appleSpeech
    case appleAnalyzer
    case simulation
    case unknown
}

/// Tüm kritik takip, sayfa sınırı, geri sıçrama ve PDF dışı konuşma eşiklerini tek noktadan yönetir.
struct MatchingConfiguration: Equatable {
    var prefixMinSpokenLength: Int = 4
    var prefixMinTargetLength: Int = 5
    var forwardEarlyDisambiguateMinDistance: Int = 5
    var backwardMaxDistance: Int = 35
    var backwardTrigramThreshold: Double = 0.88
    var recentEchoWindowSize: Int = 16
    var pageTransitionNaturalRemaining: Int = 14
    var pageTransitionContextRemaining: Int = 25
    var pageTransitionMidPageTrigramThreshold: Double = 0.88
    var pageTransitionBackwardMaxRead: Int = 10
    var pageTransitionBackwardTrigramThreshold: Double = 0.90
    var offTextStallSeconds: TimeInterval = 4.0
    var offTextMinUnmatchedSeconds: TimeInterval = 2.5
    var offTextPauseResetSeconds: TimeInterval = 3.0
    var offTextMinMeaningfulEvents: Int = 3
    var offTextSingleExitMinLength: Int = 5
    var offTextSingleExitThreshold: Double = 0.90

    static let `default` = MatchingConfiguration()
}

struct WordMatchUpdate {
    let newWordIndex: Int
    let newlyAdvancedCount: Int
    let newlySkippedIndices: [Int]
    let wasWideResync: Bool
    let confidence: Double
}

/// Tekrarlayan kelimeleri okunmuş bölge günlüğü (consumed ledger) ve yakınlık/bağlam skoru ile ayırt eder.
struct RepeatedWordDisambiguator {
    private var consumedIndices: Set<Int> = []
    private var recentConsumedQueue: [Int] = []
    private let maxRecentEchoWindow = 16

    mutating func reset() {
        consumedIndices.removeAll(keepingCapacity: true)
        recentConsumedQueue.removeAll(keepingCapacity: true)
    }

    mutating func recordConsumed(index: Int) {
        consumedIndices.insert(index)
        recentConsumedQueue.append(index)
        if recentConsumedQueue.count > maxRecentEchoWindow {
            recentConsumedQueue.removeFirst(recentConsumedQueue.count - maxRecentEchoWindow)
        }
    }

    /// Geriye dönük bir adayın gerçekten yeni bir geri-okuma mı yoksa STT yankısı mı olduğunu ayırt eder.
    func isBackwardCandidateAllowed(
        targetIndex: Int,
        matchedSpan: Int,
        currentIndex: Int,
        spokenTriplet: [String]
    ) -> Bool {
        guard targetIndex < currentIndex else { return true }
        guard matchedSpan >= 3, spokenTriplet.count >= 3 else { return false }

        let meaningfulCount = spokenTriplet.suffix(3).filter {
            $0.count >= 4 && !TextNormalizer.shortStopWords.contains($0)
        }.count
        guard meaningfulCount >= 2 else { return false }

        if recentConsumedQueue.contains(targetIndex) {
            return false
        }
        if consumedIndices.contains(targetIndex) && (currentIndex - targetIndex) < 10 {
            return false
        }
        return true
    }

    /// Uzak bir ileri sıçrama öncesinde imleç ile hedef arasında henüz okunmamış aynı kelime varsa onu tercih eder.
    func resolveForwardCandidate(
        spokenWord: String,
        prevWord: String?,
        proposedTarget: Int,
        currentIndex: Int,
        tokens: [WordToken],
        similarity: (String, String) -> Double
    ) -> Int {
        guard spokenWord.count >= 3,
              !TextNormalizer.shortStopWords.contains(spokenWord),
              proposedTarget > currentIndex,
              currentIndex < tokens.count else {
            return proposedTarget
        }

        let upper = min(proposedTarget - 1, tokens.count - 1)
        guard currentIndex <= upper else { return proposedTarget }

        var bestEarlier: (idx: Int, score: Double)?
        for idx in currentIndex...upper {
            let sim = similarity(spokenWord, tokens[idx].normalizedText)
            guard sim >= 0.88 else { continue }
            var score = sim - Double(idx - currentIndex) * 0.02
            if !consumedIndices.contains(idx) {
                score += 0.15
            }
            if let prev = prevWord, idx >= 1 {
                let leftSim = similarity(prev, tokens[idx - 1].normalizedText)
                if leftSim >= 0.82 {
                    score += 0.25 * leftSim
                }
            }
            if bestEarlier == nil || score > (bestEarlier?.score ?? -1) {
                bestEarlier = (idx, score)
            }
        }
        return bestEarlier?.idx ?? proposedTarget
    }
}

final class WordMatcherEngine {
    private var tokens: [WordToken] = []
    private(set) var currentIndex: Int = 0
    private var strictness: Double = 0.75
    private var lookaheadWindow: Int = 10
    private var localeIdentifier: String = "tr_TR"
    private var classroomMode: Bool = false
    private var wideResyncEnabled: Bool = true
    private var speechTolerance: SpeechToleranceProfile = .standard
    private var toleranceTuning: SpeechToleranceTuning = .standardBaseline

    /// Belgedeki her normalize kelimenin geçtiği indeks listesi (O(1) hızlı stall/resync arama).
    private var invertedWordIndex: [String: [Int]] = [:]
    /// Her PDF sayfasının başlangıç ve bitiş token aralığı (O(1) sayfa sınırı koruması).
    private var pageRangeByPageIndex: [Int: ClosedRange<Int>] = [:]

    var configuration: MatchingConfiguration = .default

    // Aynı partial/final akışının tekrar tekrar tetiklenmesini engellemek için sağlayıcı-duyarlı revizyon durumu
    private var lastProcessedTail: [String] = []
    private var lastConsumedTailWord: String = ""
    private var lastConsumedSpokenCount: Int = 0
    private var lastConsumedSegmentTail: [String] = []
    private var unmatchedStreak: Int = 0
    private var speakerTracker = SpeakerArticulationTracker()
    private var repeatDisambiguator = RepeatedWordDisambiguator()

    // 3+ kelime ileriye tek kelimeyle ani/yanlış sıçramaları önlemek için 2 adımlı doğrulama tamponu
    private var pendingFarJumpIndex: Int?
    private var pendingFarJumpAge: Int = 0

    // 4 Saniye Takılma Kurtarma ve Kararlı (Histerezisli) PDF Dışı Konuşma Takibi
    private var lastAdvanceTimestamp: Date?
    private var firstUnmatchedSpeechTimestamp: Date?
    private var lastUnmatchedSpeechTimestamp: Date?
    private var offTextUnmatchedWordsCount: Int = 0
    private var lastOffTextMeaningfulSignature: String = ""
    private var stallThresholdSeconds: TimeInterval { effectiveTuning.offTextDelaySeconds }
    private var offTextPauseResetSeconds: TimeInterval { configuration.offTextPauseResetSeconds }
    private var minOffTextMeaningfulEvents: Int { configuration.offTextMinMeaningfulEvents }

    // Kişisel Konuşma Profili Kalibrasyonu (İsteğe bağlı ağırlık/eşik ayarları)
    var effectiveTuning: SpeechToleranceTuning {
        switch speechTolerance {
        case .standard: return .standardBaseline
        case .articulatory: return toleranceTuning
        case .maximum: return .maximumSupport
        }
    }

    private var immediateSingleMaxJump: Int {
        switch speechTolerance {
        case .standard: return 1
        case .articulatory: return max(1, min(3, effectiveTuning.maxSkippedWords))
        case .maximum: return max(2, min(4, effectiveTuning.maxSkippedWords))
        }
    }

    private(set) var trackingState: SpeechTrackingState = .tracking
    private(set) var rejectedFalseMatchesCount: Int = 0

    // Performans & Telemetri: O(1) benzerlik önbelleği ve gecikme ölçümü
    private struct SimilarityCacheKey: Hashable {
        let spoken: String
        let target: String
        let allowArticulatory: Bool
    }
    private var similarityCache: [SimilarityCacheKey: Double] = [:]
    private var similarityCacheOrder: [SimilarityCacheKey] = []
    private var similarityCacheHead: Int = 0
    private let maxSimilarityCacheEntries = 4096
    private(set) var lastMatchLatencyMs: Double = 0.0
    private(set) var averageMatchLatencyMs: Double = 0.0
    private(set) var rollingMatchConfidence: Double = 1.0
    private(set) var cacheHitCount: Int = 0
    private var memoryWarningObserver: NSObjectProtocol?

    init() {
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.trimTransientCaches()
        }
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Bellek baskısı altında takip konumunu bozmadan geçici benzerlik önbelleğini boşaltır.
    func trimTransientCaches() {
        similarityCache.removeAll(keepingCapacity: false); similarityCacheOrder.removeAll(keepingCapacity: false); similarityCacheHead = 0
    }

    var activeSpeakerProfile: ActiveSpeakerArticulationProfile {
        speakerTracker.activeProfile
    }

    func configure(
        tokens: [WordToken],
        startIndex: Int = 0,
        strictness: Double = 0.75,
        lookaheadWindow: Int = 10,
        classroomMode: Bool = false,
        wideResyncEnabled: Bool = true,
        speechTolerance: SpeechToleranceProfile = .standard,
        toleranceTuning: SpeechToleranceTuning = .balanced,
        localeIdentifier: String = "tr_TR"
    ) {
        self.tokens = tokens
        self.currentIndex = max(0, min(startIndex, max(0, tokens.count - 1)))
        self.strictness = strictness
        self.lookaheadWindow = max(6, min(lookaheadWindow, 14))
        self.classroomMode = classroomMode
        self.wideResyncEnabled = wideResyncEnabled
        self.speechTolerance = speechTolerance
        self.toleranceTuning = toleranceTuning
        self.localeIdentifier = localeIdentifier
        self.lastProcessedTail = []
        self.lastConsumedTailWord = ""
        self.lastConsumedSpokenCount = 0
        self.unmatchedStreak = 0
        self.pendingFarJumpIndex = nil
        self.pendingFarJumpAge = 0
        self.lastAdvanceTimestamp = nil
        self.firstUnmatchedSpeechTimestamp = nil
        self.lastUnmatchedSpeechTimestamp = nil
        self.offTextUnmatchedWordsCount = 0
        lastOffTextMeaningfulSignature = ""
        lastConsumedSegmentTail = []
        self.lastOffTextMeaningfulSignature = ""
        self.lastConsumedSegmentTail = []
        self.trackingState = .tracking
        self.speakerTracker.reset()
        self.repeatDisambiguator.reset()
        self.similarityCache.removeAll(keepingCapacity: true); self.similarityCacheOrder.removeAll(keepingCapacity: true); self.similarityCacheHead = 0
        self.lastMatchLatencyMs = 0.0
        self.averageMatchLatencyMs = 0.0
        self.rollingMatchConfidence = 1.0
        self.cacheHitCount = 0

        // O(1) ters kelime indeksi ve sayfa aralıkları tablosunu kur
        var map: [String: [Int]] = [:]
        map.reserveCapacity(min(tokens.count, 8_192))
        var pageBounds: [Int: (low: Int, high: Int)] = [:]
        for (idx, tok) in tokens.enumerated() {
            let norm = tok.normalizedText
            if !norm.isEmpty {
                map[norm, default: []].append(idx)
            }
            let p = tok.pageIndex
            if let existing = pageBounds[p] {
                pageBounds[p] = (min(existing.low, idx), max(existing.high, idx))
            } else {
                pageBounds[p] = (idx, idx)
            }
        }
        self.invertedWordIndex = map
        self.pageRangeByPageIndex = pageBounds.mapValues { $0.low...$0.high }
    }

    func updateOptions(
        lookahead: Int,
        classroomMode: Bool,
        wideResyncEnabled: Bool,
        speechTolerance: SpeechToleranceProfile = .articulatory,
        toleranceTuning: SpeechToleranceTuning = .balanced
    ) {
        self.lookaheadWindow = max(6, min(lookahead, 14))
        self.classroomMode = classroomMode
        self.wideResyncEnabled = wideResyncEnabled
        self.speechTolerance = speechTolerance
        self.toleranceTuning = toleranceTuning
        self.similarityCache.removeAll(keepingCapacity: true); self.similarityCacheOrder.removeAll(keepingCapacity: true); self.similarityCacheHead = 0
    }

    func updateTuning(
        strictness: Double,
        lookaheadWindow: Int,
        localeIdentifier: String,
        classroomMode: Bool = false,
        wideResyncEnabled: Bool = true,
        speechTolerance: SpeechToleranceProfile = .standard,
        toleranceTuning: SpeechToleranceTuning? = nil
    ) {
        self.strictness = strictness
        self.lookaheadWindow = max(6, min(lookaheadWindow, 14))
        self.localeIdentifier = localeIdentifier
        self.classroomMode = classroomMode
        self.wideResyncEnabled = wideResyncEnabled
        self.speechTolerance = speechTolerance
        if let toleranceTuning {
            self.toleranceTuning = toleranceTuning
        }
        self.similarityCache.removeAll(keepingCapacity: true); self.similarityCacheOrder.removeAll(keepingCapacity: true); self.similarityCacheHead = 0
    }

    func jump(to index: Int) {
        guard !tokens.isEmpty else { return }
        currentIndex = max(0, min(index, tokens.count - 1))
        repeatDisambiguator.reset()
        lastProcessedTail = []
        lastConsumedTailWord = ""
        lastConsumedSpokenCount = 0
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        lastAdvanceTimestamp = nil
        firstUnmatchedSpeechTimestamp = nil
        lastUnmatchedSpeechTimestamp = nil
        offTextUnmatchedWordsCount = 0
        lastOffTextMeaningfulSignature = ""
        lastConsumedSegmentTail = []
        trackingState = .tracking
    }

    func resetTranscriptBuffer() {
        lastProcessedTail = []
        lastConsumedTailWord = ""
        lastConsumedSpokenCount = 0
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        lastAdvanceTimestamp = nil
        firstUnmatchedSpeechTimestamp = nil
        lastUnmatchedSpeechTimestamp = nil
        offTextUnmatchedWordsCount = 0
        lastOffTextMeaningfulSignature = ""
        lastConsumedSegmentTail = []
        trackingState = .tracking
    }

    /// Ses kuyruğu taşması veya ağ kopması sonrası STT sürekliliğinin bozulduğunu işaretler:
    /// eski partial/pending sıçrama durumunu temizler ve güvenli yeniden hizalama (recoveringFromStall) moduna geçer.
    func notifyAudioDiscontinuity() {
        lastProcessedTail = []
        lastConsumedTailWord = ""
        lastConsumedSpokenCount = 0
        lastConsumedSegmentTail = []
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        unmatchedStreak = 0
        if trackingState == .tracking {
            trackingState = .recoveringFromStall
        }
    }

    // MARK: - Sayfa Sınırı Koruması (O(1))

    private var currentPageIndex: Int {
        guard currentIndex < tokens.count else { return tokens.last?.pageIndex ?? 0 }
        return tokens[currentIndex].pageIndex
    }

    /// Bir adayın (candidateIndex) sayfa sınırını ihlal edip etmediğini doğrular.
    /// - Aynı sayfa: her zaman serbest.
    /// - Sonraki sayfa (+1):
    ///   * Mevcut sayfanın son 14 kelimesindeysek ve aday doğal ileri bakış penceresindeyse anında serbest (sıfır gecikme).
    ///   * Son 25 kelimedeysek güçlü bigram (>= 0.85) veya trigram (>= 0.82) ile serbest.
    ///   * Sayfanın ortasındaysak (> 25 kelime kalmışsa) YALNIZCA güçlü 3'lü trigram (>= 0.88, en az 2 anlamlı kelime) ile serbest.
    /// - Önceki sayfa (-1): yalnızca yeni sayfada ilk 10 kelimedeysek + güçlü 3'lü trigram (>= 0.90) ile serbest.
    /// - 2 veya daha fazla sayfa uzaklık: otomatik STT sıçraması tamamen engellenir.
    private func isPageTransitionAllowed(
        to candidateIndex: Int,
        matchedSpan: Int,
        avgConfidence: Double,
        spokenWords: [String],
        effectiveLookahead: Int
    ) -> Bool {
        guard currentIndex < tokens.count,
              candidateIndex >= 0,
              candidateIndex < tokens.count else {
            return false
        }

        let curPage = tokens[currentIndex].pageIndex
        let targetPage = tokens[candidateIndex].pageIndex
        if targetPage == curPage {
            return true
        }

        let pageDelta = targetPage - curPage
        // 2+ sayfa öteye veya geriye otomatik STT sıçraması yasak
        guard abs(pageDelta) == 1 else {
            return false
        }

        let curRange = pageRangeByPageIndex[curPage] ?? (currentIndex...currentIndex)

        if pageDelta == 1 {
            let remainingOnCurrentPage = max(0, curRange.upperBound - currentIndex)
            // Doğal sayfa sonu geçişi: sıfır gecikme
            if remainingOnCurrentPage <= 14 && candidateIndex <= curRange.upperBound + effectiveLookahead {
                return true
            }
            // Sayfa sonuna yakın kurtarma: güçlü bigram veya trigram
            if remainingOnCurrentPage <= 25 {
                if matchedSpan >= 3 && avgConfidence >= 0.82 { return true }
                if matchedSpan >= 2 && avgConfidence >= 0.85 { return true }
                return false
            }
            // Sayfa ortasından sonraki sayfaya atlama: yalnızca katı 3'lü trigram
            guard matchedSpan >= 3 && avgConfidence >= 0.88 else { return false }
            let meaningful = spokenWords.suffix(3).filter {
                $0.count >= 4 && !TextNormalizer.shortStopWords.contains($0)
            }.count
            return meaningful >= 2
        } else {
            // pageDelta == -1 (önceki sayfaya geri dönüş): yalnızca sayfa başında + katı 3'lü trigram
            let readOnCurrentPage = max(0, currentIndex - curRange.lowerBound)
            guard readOnCurrentPage <= 10,
                  matchedSpan >= 3,
                  avgConfidence >= 0.90 else {
                return false
            }
            let meaningful = spokenWords.suffix(3).filter {
                $0.count >= 4 && !TextNormalizer.shortStopWords.contains($0)
            }.count
            return meaningful >= 2
        }
    }

    // MARK: - Adaptif Fonetik & Artikulasyon Benzerlik Hesabı

    private func effectiveSimilarity(
        spoken: String,
        target: String,
        allowArticulatory: Bool = true
    ) -> Double {
        if spoken == target { return 1.0 }
        guard !spoken.isEmpty, !target.isEmpty else { return 0.0 }

        let cacheKey = SimilarityCacheKey(spoken: spoken, target: target, allowArticulatory: allowArticulatory)
        if let cached = similarityCache[cacheKey] {
            cacheHitCount += 1
            return cached
        }
        let computed = computeEffectiveSimilarity(spoken: spoken, target: target, allowArticulatory: allowArticulatory)
        if similarityCache.count >= maxSimilarityCacheEntries {
            while similarityCacheHead < similarityCacheOrder.count {
                let oldest = similarityCacheOrder[similarityCacheHead]
                similarityCacheHead += 1
                if similarityCache.removeValue(forKey: oldest) != nil {
                    break
                }
            }
            if similarityCacheHead >= 1024 && similarityCacheHead * 2 >= similarityCacheOrder.count {
                similarityCacheOrder.removeFirst(similarityCacheHead)
                similarityCacheHead = 0
            }
        }
        similarityCache[cacheKey] = computed
        similarityCacheOrder.append(cacheKey)
        return computed
    }

    private func computeEffectiveSimilarity(
        spoken: String,
        target: String,
        allowArticulatory: Bool
    ) -> Double {
        // Y1: Sayısal PDF token'ı (örn. "1071") konuşulan sözcük karşılığıyla ("bin", "yetmiş", "bir") eşleştir
        if target.allSatisfy({ $0.isNumber }) && !spoken.allSatisfy({ $0.isNumber }) {
            let expanded = TextNormalizer.expandNumberToWords(target, localeIdentifier: localeIdentifier)
            if !expanded.isEmpty {
                var bestNumSim = 0.0
                for part in expanded {
                    if spoken == part { return 0.96 }
                    let s = TextNormalizer.similarity(spoken, part)
                    if s > bestNumSim { bestNumSim = s }
                }
                if bestNumSim >= 0.86 { return min(0.95, bestNumSim) }
            }
        }
        if spoken.allSatisfy({ $0.isNumber }) && !target.allSatisfy({ $0.isNumber }) {
            let expanded = TextNormalizer.expandNumberToWords(spoken, localeIdentifier: localeIdentifier)
            if expanded.contains(target) { return 0.95 }
        }

        let lexical = TextNormalizer.similarity(spoken, target)
        if lexical >= 0.96 { return lexical }
        let base = lexical < 0.85 ? max(lexical, TextNormalizer.phoneticSimilarity(spoken, target)) : lexical
        guard allowArticulatory, speechTolerance != .standard else { return base }

        let profile = speakerTracker.activeProfile
        let tuning = effectiveTuning
        let art = SpeechArticulationEngine.similarity(
            spoken: spoken,
            target: target,
            profile: speechTolerance,
            speakerProfile: profile,
            tuning: tuning
        )
        return max(base, art)
    }

    /// Gerçek zamanlı gelen partial veya final konuşma metnini ileri bakış penceresiyle eşleştirir.
    func processTranscript(
        _ transcript: String,
        isFinal: Bool = true,
        source: TranscriptSource = .unknown,
        now: Date = Date()
    ) -> WordMatchUpdate? {
        let t0 = CFAbsoluteTimeGetCurrent()
        let spokenWords = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        let result = processTranscriptCore(spokenWords: spokenWords, isFinal: isFinal, source: source, now: now)
        if result != nil {
            if isFinal {
                lastConsumedTailWord = ""
                lastConsumedSpokenCount = 0
                lastConsumedSegmentTail = Array(spokenWords.suffix(3))
            } else {
                lastConsumedTailWord = spokenWords.last ?? ""
                lastConsumedSpokenCount = spokenWords.count
                lastConsumedSegmentTail = Array(spokenWords.suffix(3))
            }
        }
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
        lastMatchLatencyMs = elapsedMs
        averageMatchLatencyMs = averageMatchLatencyMs == 0 ? elapsedMs : (0.25 * elapsedMs + 0.75 * averageMatchLatencyMs)
        if let res = result {
            rollingMatchConfidence = 0.30 * res.confidence + 0.70 * rollingMatchConfidence
        }
        return result
    }

    private func nearestEarlierMatch(for spoken: String, prevWord: String? = nil, before distantTarget: Int) -> Int? {
        let allowArt = speechTolerance != .standard
        let resolved = repeatDisambiguator.resolveForwardCandidate(
            spokenWord: spoken,
            prevWord: prevWord,
            proposedTarget: distantTarget,
            currentIndex: currentIndex,
            tokens: tokens
        ) { s, t in
            self.effectiveSimilarity(spoken: s, target: t, allowArticulatory: allowArt)
        }
        return resolved < distantTarget ? resolved : nil
    }

    private func processTranscriptCore(spokenWords: [String], isFinal: Bool, source: TranscriptSource, now: Date) -> WordMatchUpdate? {
        guard !tokens.isEmpty, currentIndex < tokens.count else { return nil }
        guard !spokenWords.isEmpty else { return nil }

        let recentSpoken = Array(spokenWords.suffix(4))
        guard !recentSpoken.isEmpty else { return nil }

        if recentSpoken == lastProcessedTail {
            // Aynı kuyruk 4 sn boyunca takılı kaldıysa kurtarmayı yine de dene (ama sessizlikte değil)
            let anchor = lastAdvanceTimestamp ?? firstUnmatchedSpeechTimestamp ?? now
            if now.timeIntervalSince(anchor) >= stallThresholdSeconds {
                return evaluateStallRecoveryOrOffText(recentSpoken: recentSpoken, isNewSpeech: false, now: now)
            }
            return nil
        }
        lastProcessedTail = recentSpoken

        let effectiveLookahead = classroomMode ? max(lookaheadWindow, 14) : lookaheadWindow
        let windowEnd = min(tokens.count - 1, currentIndex + effectiveLookahead)
        guard currentIndex <= windowEnd else { return nil }

        let anchorSpoken = recentSpoken

        if let lastWordOnly = anchorSpoken.last,
           anchorSpoken.count == 1,
           lastWordOnly.count < 2 {
            return nil
        }

        if pendingFarJumpIndex != nil {
            pendingFarJumpAge += 1
            if pendingFarJumpAge > 3 {
                pendingFarJumpIndex = nil
                pendingFarJumpAge = 0
            }
        }

        let lastWord = anchorSpoken[anchorSpoken.count - 1]
        let prevWord: String? = anchorSpoken.count >= 2 ? anchorSpoken[anchorSpoken.count - 2] : nil

        // Sağlayıcı-duyarlı STT revizyon koruması:
        // - Deepgram: 1 kelimelik interim parçaları asla düşürmez; yalnızca aynı interim segmentinin
        //   birebir final tekrarıyla (< 1.0 sn) çift ilerlemeyi engeller.
        // - Apple Speech / Analyzer / Unknown: 2+ kelimelik kümülatif partial revizyonunda
        //   tüketilmiş son kelimeyle ikinci kez sıçramayı engeller.
        if source != .deepgram, !isFinal,
                  spokenWords.count >= 2,
                  !lastConsumedTailWord.isEmpty,
                  spokenWords.count == lastConsumedSpokenCount,
                  lastWord == lastConsumedTailWord,
                  let lastAdv = lastAdvanceTimestamp,
                  now.timeIntervalSince(lastAdv) < 1.2 {
            return nil
        }

        // 0.5 Öncelik: Bekleyen uzak sıçrama adayı (3+ kelime ileri) bir sonraki kelimeyle doğrulanırsa onayla
        if let pendingIdx = pendingFarJumpIndex, pendingIdx >= currentIndex + 3 {
            let confirmEnd = min(tokens.count - 1, pendingIdx + 2)
            if pendingIdx + 1 <= confirmEnd {
                for nextIdx in (pendingIdx + 1)...confirmEnd {
                    let targetWord = tokens[nextIdx].normalizedText
                    let sim = effectiveSimilarity(
                        spoken: lastWord,
                        target: targetWord,
                        allowArticulatory: speechTolerance != .standard && !TextNormalizer.shortStopWords.contains(lastWord)
                    )
                    if sim >= 0.78,
                       isPageTransitionAllowed(
                           to: nextIdx,
                           matchedSpan: 2,
                           avgConfidence: sim,
                           spokenWords: prevWord.map { [$0, lastWord] } ?? [lastWord],
                           effectiveLookahead: effectiveLookahead
                       ) {
                        speakerTracker.observeConfirmedMatch(spoken: lastWord, target: targetWord)
                        return commitAdvance(to: nextIdx, matchedSpan: 2, confidence: min(1.0, sim), now: now)
                    }
                }
            }
        }

        // 1. Öncelik: 2 Kelimelik Bağlamsal Eşleştirme (Bigram)
        if let prev = prevWord {
            var bestBigramTarget: Int?
            var bestBigramScore: Double = 0.0
            let hasMeaningfulBigramWord = !TextNormalizer.shortStopWords.contains(prev) || !TextNormalizer.shortStopWords.contains(lastWord)
            let allowArtPrev = speechTolerance != .standard && !TextNormalizer.shortStopWords.contains(prev)
            let allowArtLast = speechTolerance != .standard && !TextNormalizer.shortStopWords.contains(lastWord)
            let baseBiThreshold: Double = speechTolerance == .standard ? max(0.72, strictness - 0.05) : max(0.68, effectiveTuning.strictnessLevel - 0.05)

            for candidate in max(1, currentIndex)...windowEnd {
                let distance = candidate - currentIndex
                if !hasMeaningfulBigramWord && distance > 2 {
                    continue
                }

                let requiredBiThreshold: Double
                if distance >= 7 {
                    requiredBiThreshold = max(baseBiThreshold, 0.85)
                } else if distance >= 4 {
                    requiredBiThreshold = max(baseBiThreshold, 0.80)
                } else {
                    requiredBiThreshold = baseBiThreshold
                }

                let simLast = effectiveSimilarity(spoken: lastWord, target: tokens[candidate].normalizedText, allowArticulatory: allowArtLast)
                guard simLast >= requiredBiThreshold else { continue }
                let simPrev = effectiveSimilarity(spoken: prev, target: tokens[candidate - 1].normalizedText, allowArticulatory: allowArtPrev)
                guard simPrev >= requiredBiThreshold else { continue }

                let avgSim = (simPrev + simLast) / 2.0
                guard isPageTransitionAllowed(
                    to: candidate,
                    matchedSpan: 2,
                    avgConfidence: avgSim,
                    spokenWords: [prev, lastWord],
                    effectiveLookahead: effectiveLookahead
                ) else { continue }

                let distancePenalty = Double(distance) * 0.028
                let score = avgSim - distancePenalty
                if score > bestBigramScore {
                    bestBigramScore = score
                    bestBigramTarget = candidate
                }
            }

            if let target = bestBigramTarget, target >= currentIndex {
                // Yalnızca uzak (+5 ve üzeri) bigram sıçramalarında arada okunmamış aynı kelime varsa onu tercih et
                if target - currentIndex >= 5,
                   let earlier = nearestEarlierMatch(for: lastWord, prevWord: prev, before: target) {
                    speakerTracker.observeConfirmedMatch(spoken: lastWord, target: tokens[earlier].normalizedText)
                    return commitAdvance(to: earlier, matchedSpan: 1, confidence: 0.94, now: now)
                }
                speakerTracker.observeConfirmedMatch(spoken: prev, target: tokens[target - 1].normalizedText)
                speakerTracker.observeConfirmedMatch(spoken: lastWord, target: tokens[target].normalizedText)
                return commitAdvance(to: target, matchedSpan: 2, confidence: min(1.0, bestBigramScore), now: now)
            }

            // 1.2 Öncelik (Kelime Atlama Koruması): Okuyucu PDF'te 1-N kelime atladıysa (prev + boşluk + lastWord) anında yakala
            if effectiveTuning.wordSkipResilienceEnabled && hasMeaningfulBigramWord {
                let anchorStart = max(0, currentIndex - 2)
                let anchorMax = min(windowEnd, currentIndex + 4)
                var bestSkipTarget: Int?
                var bestSkipScore: Double = 0.0

                if anchorStart <= anchorMax {
                    for anchorIdx in anchorStart...anchorMax {
                        let simA = effectiveSimilarity(
                            spoken: prev,
                            target: tokens[anchorIdx].normalizedText,
                            allowArticulatory: allowArtPrev
                        )
                        guard simA >= 0.80 else { continue }

                        let minTarget = max(currentIndex, anchorIdx + 2)
                        let maxTarget = min(windowEnd, anchorIdx + 1 + max(1, effectiveTuning.maxSkippedWords))
                        guard minTarget <= maxTarget else { continue }

                        for targetIdx in minTarget...maxTarget {
                            let simB = effectiveSimilarity(
                                spoken: lastWord,
                                target: tokens[targetIdx].normalizedText,
                                allowArticulatory: allowArtLast
                            )
                            guard simB >= 0.80 else { continue }

                            let skippedGap = targetIdx - anchorIdx - 1
                            let gapPenalty = Double(skippedGap) * 0.04
                            let score = ((simA + simB) / 2.0) - gapPenalty
                            guard isPageTransitionAllowed(
                                to: targetIdx,
                                matchedSpan: 2,
                                avgConfidence: score,
                                spokenWords: [prev, lastWord],
                                effectiveLookahead: effectiveLookahead
                            ) else { continue }

                            if score > bestSkipScore {
                                bestSkipScore = score
                                bestSkipTarget = targetIdx
                            }
                        }
                    }
                }

                if let target = bestSkipTarget {
                    speakerTracker.observeConfirmedMatch(spoken: lastWord, target: tokens[target].normalizedText)
                    return commitAdvance(to: target, matchedSpan: 1, confidence: min(1.0, bestSkipScore), now: now)
                }
            }
        }

        // 1.5 Öncelik: Ultra-Hızlı Canlı Ön-Ek Eşleşmesi (uzun Türkçe kelimede 4. harfte anında yakalama)
        // PDF dışı konuşma modundayken kısa ön-eklerle yanlış çıkış yapmamak için yalnızca normal takipte çalışır.
        if trackingState != .offTextSpeech && lastWord.count >= 4 {
            let expectedNext = tokens[currentIndex].normalizedText
            if expectedNext.count >= 5 && expectedNext.hasPrefix(lastWord) {
                return commitAdvance(to: currentIndex, matchedSpan: 1, confidence: 0.86, now: now)
            }
        }

        // 2. Öncelik: Tek Kelime Eşleşmesi (referans davranış: yakın +2 anında ilerler, uzak sıçrama 2 adımlı doğrulanır;
        // offTextSpeech durumu yalnızca bilgilendirme/giriş histerezisi içindir, metne dönüşü asla kilitlemez)
        let isStopWord = TextNormalizer.shortStopWords.contains(lastWord)
        let allowArtSingle = speechTolerance != .standard && !isStopWord
        let effectiveSingleBase: Double = speechTolerance == .standard ? strictness : min(strictness, effectiveTuning.strictnessLevel)
        let effectiveImmediateMaxJump = isStopWord ? 1 : max(2, immediateSingleMaxJump)

        var bestImmediateTarget: Int?
        var bestImmediateScore: Double = 0.0

        var bestFarCandidate: Int?
        var bestFarScore: Double = 0.0

        for candidate in currentIndex...windowEnd {
            let distFromCursor = candidate - currentIndex

            if isStopWord && distFromCursor > 1 { continue }
            if lastWord.count <= 2 && distFromCursor > 1 { continue }

            let targetWord = tokens[candidate].normalizedText
            let sim = effectiveSimilarity(spoken: lastWord, target: targetWord, allowArticulatory: allowArtSingle)

            let baseThreshold: Double
            if targetWord.count >= 6 && candidate == currentIndex {
                baseThreshold = (speechTolerance == .maximum) ? 0.68 : 0.70
            } else {
                baseThreshold = effectiveSingleBase
            }
            let requiredThreshold = isStopWord ? 0.94 : baseThreshold

            guard sim >= requiredThreshold else { continue }
            guard isPageTransitionAllowed(
                to: candidate,
                matchedSpan: 1,
                avgConfidence: sim,
                spokenWords: [lastWord],
                effectiveLookahead: effectiveLookahead
            ) else { continue }

            if distFromCursor <= effectiveImmediateMaxJump {
                let distancePenalty = Double(distFromCursor) * (isStopWord ? 0.25 : 0.065)
                let score = sim - distancePenalty
                if score > bestImmediateScore {
                    bestImmediateScore = score
                    bestImmediateTarget = candidate
                }
            } else if !isStopWord && lastWord.count >= 4 && sim >= 0.88 {
                let score = sim - (Double(distFromCursor) * 0.04)
                if score > bestFarScore {
                    bestFarScore = score
                    bestFarCandidate = candidate
                }
            }
        }

        if let target = bestImmediateTarget {
            let targetWord = tokens[target].normalizedText
            if !isStopWord {
                speakerTracker.observeConfirmedMatch(spoken: lastWord, target: targetWord)
            }
            return commitAdvance(to: target, matchedSpan: 1, confidence: min(1.0, bestImmediateScore), now: now)
        }

        if let farCandidate = bestFarCandidate {
            pendingFarJumpIndex = farCandidate
            pendingFarJumpAge = 0
            rejectedFalseMatchesCount += 1
        }

        // 3. Öncelik (Sınıf / Uzak Ses Kurtarma): ardışık 2-3 anlamlı kelimeyle hızlı resync (sayfa sınırı korumalı)
        if wideResyncEnabled && recentSpoken.count >= 2 {
            let meaningfulCount = recentSpoken.filter {
                !TextNormalizer.shortStopWords.contains($0) && $0.count >= 4
            }.count
            if meaningfulCount >= 2 {
                unmatchedStreak += 1
                if unmatchedStreak >= 2 {
                    if let resyncTarget = attemptWideResync(
                        recentSpoken: recentSpoken,
                        startAfter: windowEnd,
                        requireStrongTrigramOnly: unmatchedStreak < 4,
                        effectiveLookahead: effectiveLookahead
                    ) {
                        return commitAdvance(to: resyncTarget, matchedSpan: 2, wasWideResync: true, confidence: 0.85, now: now)
                    }
                }
            }
        }

        // 4. Öncelik: 4 Saniyelik Ses-Aktif Takılma Kurtarma ve Kararlı PDF Dışı Konuşma (Off-Text) Tespiti
        return evaluateStallRecoveryOrOffText(recentSpoken: recentSpoken, isNewSpeech: true, now: now)
    }

    /// Ses geldiği halde imleç 4 saniye boyunca hareket etmediyse sayfa-öncelikli kurtarma dener;
    /// gerçekten ardışık anlamlı PDF dışı konuşma varsa kararlı şekilde offTextSpeech durumuna geçer.
    private func evaluateStallRecoveryOrOffText(
        recentSpoken: [String],
        isNewSpeech: Bool,
        now: Date
    ) -> WordMatchUpdate? {
        if lastAdvanceTimestamp == nil {
            lastAdvanceTimestamp = now
        }

        // Uzun sessizlik (> 3 sn) sonrasında gelen ilk kelimeyi "4 saniyedir PDF dışı konuşuluyor" sayma
        if let prevUnmatched = lastUnmatchedSpeechTimestamp,
           now.timeIntervalSince(prevUnmatched) > offTextPauseResetSeconds {
            firstUnmatchedSpeechTimestamp = now
            offTextUnmatchedWordsCount = 0
        lastOffTextMeaningfulSignature = ""
        lastConsumedSegmentTail = []
        }
        if firstUnmatchedSpeechTimestamp == nil {
            firstUnmatchedSpeechTimestamp = now
        }
        if isNewSpeech {
            lastUnmatchedSpeechTimestamp = now
        }

        let meaningfulWords = recentSpoken.filter {
            !TextNormalizer.shortStopWords.contains($0) && $0.count >= 4
        }
        let hasMeaningfulWord = !meaningfulWords.isEmpty
        if isNewSpeech, let latestMeaningful = meaningfulWords.last {
            let isSameRevision: Bool
            if lastOffTextMeaningfulSignature.isEmpty {
                isSameRevision = false
            } else if latestMeaningful == lastOffTextMeaningfulSignature
                || latestMeaningful.hasPrefix(lastOffTextMeaningfulSignature)
                || lastOffTextMeaningfulSignature.hasPrefix(latestMeaningful) {
                isSameRevision = true
            } else {
                isSameRevision = TextNormalizer.similarity(latestMeaningful, lastOffTextMeaningfulSignature) >= 0.78
            }
            if !isSameRevision {
                offTextUnmatchedWordsCount += 1
                lastOffTextMeaningfulSignature = latestMeaningful
            }
        }

        let elapsedSinceAdvance = now.timeIntervalSince(lastAdvanceTimestamp ?? now)
        let elapsedUnmatchedSpeech = now.timeIntervalSince(firstUnmatchedSpeechTimestamp ?? now)
        guard elapsedSinceAdvance >= stallThresholdSeconds, elapsedUnmatchedSpeech >= 2.2 else {
            return nil
        }

        // Okuyucu uzun sessiz duraklamanın ardından sıradaki kelimeyi heceliyorsa yanlış PDF dışı uyarısı verme
        if currentIndex < tokens.count, let lastFrag = recentSpoken.last, lastFrag.count >= 2 {
            let expectedNext = tokens[currentIndex].normalizedText
            let mergedTail = recentSpoken.suffix(2).joined()
            if expectedNext.hasPrefix(lastFrag) || (mergedTail.count >= 3 && expectedNext.hasPrefix(mergedTail)) {
                return nil
            }
        }

        // Dolgu ses / kısa durak sözcüğü (eee, bir, ve...) tek başına PDF dışı konuşma sayılmaz
        guard hasMeaningfulWord else {
            return nil
        }

        if trackingState == .tracking {
            trackingState = .recoveringFromStall
        }

        let effectiveLookahead = classroomMode ? max(lookaheadWindow, 14) : lookaheadWindow
        if let recovered = attemptStallRecoveryFromCursor(recentSpoken: recentSpoken, effectiveLookahead: effectiveLookahead) {
            return commitAdvance(
                to: recovered.index,
                matchedSpan: recovered.span,
                wasWideResync: true,
                confidence: recovered.confidence,
                now: now
            )
        }

        // Kararlı histerezis: en az 3 ayrı anlamlı eşleşmeyen konuşma olayı olmadan offTextSpeech'e geçme
        if offTextUnmatchedWordsCount >= minOffTextMeaningfulEvents && elapsedUnmatchedSpeech >= 2.5 {
            trackingState = .offTextSpeech
        } else if trackingState == .recoveringFromStall {
            trackingState = .tracking
        }
        return nil
    }

    /// Kaldığı yerden (`currentIndex`) başlayarak SAYFA ÖNCELİKLİ kurtarma:
    /// 0) O(1) ters kelime indeksi (önce aynı sayfa, sonra sayfa sınırı onaylı sonraki sayfa; bağlam zorunlu)
    /// 1A) Yakın ileri bigram (0...+35)
    /// 1B) Aynı sayfada benzersiz 5+ harfli tek kelime (0...+25)
    /// 2) Geniş ileri (+36...+220) trigram / anlamlı bigram (sayfa sınırı korumalı)
    /// 3) Korumalı geri dönüş (-35...-1) yalnızca 3'lü güçlü trigram + RepeatedWordDisambiguator + sayfa sınırı onayı
    private func attemptStallRecoveryFromCursor(
        recentSpoken: [String],
        effectiveLookahead: Int
    ) -> (index: Int, span: Int, confidence: Double)? {
        guard !recentSpoken.isEmpty, currentIndex < tokens.count else { return nil }

        let allowArt = speechTolerance != .standard
        let curPage = currentPageIndex
        let wLast = recentSpoken[recentSpoken.count - 1]
        let wPrev: String? = recentSpoken.count >= 2 ? recentSpoken[recentSpoken.count - 2] : nil
        let wPrev2: String? = recentSpoken.count >= 3 ? recentSpoken[recentSpoken.count - 3] : nil
        let isLastMeaningful = wLast.count >= 4 && !TextNormalizer.shortStopWords.contains(wLast)

        // HIZLI YOL (O(1) Ters İndeks): Önce aynı sayfa, sonra sayfa sınırı onaylı sonraki sayfa
        let fastForwardEnd = min(tokens.count - 1, currentIndex + 220)
        if currentIndex <= fastForwardEnd {
            let allHits = indexedPositions(for: wLast, in: currentIndex...fastForwardEnd)
            if !allHits.isEmpty {
                let samePageHits = allHits.filter { tokens[$0].pageIndex == curPage }
                let nextPageHits = allHits.filter { tokens[$0].pageIndex == curPage + 1 }
                let orderedHits = samePageHits + nextPageHits

                // Önce 2-3 kelimelik bağlamla doğrula
                if let prev = wPrev {
                    for idx in orderedHits where idx >= 1 {
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        if s1 >= 0.78 {
                            if let prev2 = wPrev2, idx >= 2 {
                                let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                                if s0 >= 0.78 {
                                    let avg3 = (1.0 + s1 + s0) / 3.0
                                    if isPageTransitionAllowed(
                                        to: idx,
                                        matchedSpan: 3,
                                        avgConfidence: avg3,
                                        spokenWords: [prev2, prev, wLast],
                                        effectiveLookahead: effectiveLookahead
                                    ) {
                                        return (idx, 3, avg3)
                                    }
                                }
                            }
                            if idx - currentIndex <= 35 || (!TextNormalizer.shortStopWords.contains(prev) && isLastMeaningful) {
                                let avg2 = (1.0 + s1) / 2.0
                                if isPageTransitionAllowed(
                                    to: idx,
                                    matchedSpan: 2,
                                    avgConfidence: avg2,
                                    spokenWords: [prev, wLast],
                                    effectiveLookahead: effectiveLookahead
                                ) {
                                    return (idx, 2, avg2)
                                }
                            }
                        }
                    }
                }
                // Yalnızca AYNI SAYFADA yakın 25 kelimede benzersiz 5+ harfli tek kelime tam eşleşmesi
                if trackingState != .offTextSpeech && wLast.count >= 5 && isLastMeaningful {
                    let nearEnd = min(tokens.count - 1, currentIndex + 25)
                    let nearSamePageHits = samePageHits.filter { $0 <= nearEnd }
                    if nearSamePageHits.count == 1, let onlyIdx = nearSamePageHits.first {
                        return (onlyIdx, 1, 0.96)
                    }
                }
            }
        }

        // BÖLGE 1A: Yakın ileri bigram (currentIndex ... +35) — sayfa sınırı korumalı
        let zone1End = min(tokens.count - 1, currentIndex + 35)
        if let prev = wPrev, max(1, currentIndex) <= zone1End {
            var bestIdx: Int?
            var bestScore: Double = 0.0
            for idx in max(1, currentIndex)...zone1End {
                let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                guard s2 >= 0.76 else { continue }
                let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                guard s1 >= 0.76 else { continue }

                let avg = (s1 + s2) / 2.0
                guard isPageTransitionAllowed(
                    to: idx,
                    matchedSpan: 2,
                    avgConfidence: avg,
                    spokenWords: [prev, wLast],
                    effectiveLookahead: effectiveLookahead
                ) else { continue }

                let samePageBonus: Double = (tokens[idx].pageIndex == curPage) ? 0.05 : 0.0
                let prox = 1.0 - (Double(idx - currentIndex) * 0.005)
                let score = (avg * prox) + samePageBonus
                if score > bestScore {
                    bestScore = score
                    bestIdx = idx
                }
            }
            if let idx = bestIdx {
                return (idx, 2, min(0.95, bestScore))
            }
        }

        // BÖLGE 1B: Yalnızca AYNI SAYFADA yakın ileri benzersiz ayırt edici tek kelime (0 ... +25)
        let uniqueZoneEnd = min(tokens.count - 1, currentIndex + 25)
        if trackingState != .offTextSpeech && wLast.count >= 5 && isLastMeaningful && currentIndex <= uniqueZoneEnd {
            var uniqueMatch: (Int, Double)?
            var matchCount = 0
            for idx in currentIndex...uniqueZoneEnd where tokens[idx].pageIndex == curPage {
                let sim = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                if sim >= 0.86 {
                    matchCount += 1
                    uniqueMatch = (idx, sim)
                    if matchCount > 1 { break }
                }
            }
            if matchCount == 1, let only = uniqueMatch {
                return (only.0, 1, only.1)
            }
        }

        // BÖLGE 2: Geniş ileri (+36 ... +220) — önce aynı sayfa, sonra sayfa sınırı onaylı sonraki sayfa
        let zone2Start = min(tokens.count - 1, currentIndex + 36)
        let zone2End = min(tokens.count - 1, currentIndex + 220)
        if zone2Start <= zone2End && currentIndex + 36 < tokens.count {
            if let prev2 = wPrev2, let prev = wPrev {
                let triStart = max(2, zone2Start)
                if triStart <= zone2End {
                    var crossPageCandidate: (Int, Double)?
                    for idx in triStart...zone2End {
                        let p = tokens[idx].pageIndex
                        guard p == curPage || p == curPage + 1 else { continue }
                        let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                        guard s2 >= 0.78 else { continue }
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        guard s1 >= 0.78 else { continue }
                        let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                        if s0 >= 0.78 {
                            let avg = (s0 + s1 + s2) / 3.0
                            if p == curPage {
                                return (idx, 3, avg)
                            } else if crossPageCandidate == nil,
                                      isPageTransitionAllowed(
                                          to: idx,
                                          matchedSpan: 3,
                                          avgConfidence: avg,
                                          spokenWords: [prev2, prev, wLast],
                                          effectiveLookahead: effectiveLookahead
                                      ) {
                                crossPageCandidate = (idx, avg)
                            }
                        }
                    }
                    if let cp = crossPageCandidate {
                        return (cp.0, 3, cp.1)
                    }
                }
            }

            if let prev = wPrev,
               !TextNormalizer.shortStopWords.contains(prev),
               isLastMeaningful,
               prev.count >= 4 {
                let biStart = max(1, zone2Start)
                if biStart <= zone2End {
                    for idx in biStart...zone2End where tokens[idx].pageIndex == curPage {
                        let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                        guard s2 >= 0.83 else { continue }
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        if s1 >= 0.83 {
                            return (idx, 2, (s1 + s2) / 2.0)
                        }
                    }
                }
            }
        }

        // BÖLGE 3: Korumalı geri dönüş (-35 ... -1) — yalnızca 3'lü güçlü trigram + RepeatedWordDisambiguator + sayfa sınırı
        if currentIndex >= 3, let prev2 = wPrev2, let prev = wPrev {
            let backStart = max(2, currentIndex - 35)
            let backEnd = min(tokens.count - 1, currentIndex - 1)
            if backStart <= backEnd {
                for idx in stride(from: backEnd, through: backStart, by: -1) {
                    let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                    guard s2 >= 0.88 else { continue }
                    let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                    guard s1 >= 0.88 else { continue }
                    let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                    if s0 >= 0.88 {
                        let avg = (s0 + s1 + s2) / 3.0
                        if repeatDisambiguator.isBackwardCandidateAllowed(
                            targetIndex: idx,
                            matchedSpan: 3,
                            currentIndex: currentIndex,
                            spokenTriplet: [prev2, prev, wLast]
                        ),
                           isPageTransitionAllowed(
                               to: idx,
                               matchedSpan: 3,
                               avgConfidence: avg,
                               spokenWords: [prev2, prev, wLast],
                               effectiveLookahead: effectiveLookahead
                           ) {
                            return (idx, 3, avg)
                        }
                    }
                }
            }
        }

        return nil
    }

    private func attemptWideResync(
        recentSpoken: [String],
        startAfter: Int,
        requireStrongTrigramOnly: Bool,
        effectiveLookahead: Int
    ) -> Int? {
        let w2 = recentSpoken[recentSpoken.count - 1]
        let w1 = recentSpoken[recentSpoken.count - 2]
        let w0: String? = recentSpoken.count >= 3 ? recentSpoken[recentSpoken.count - 3] : nil

        let meaningfulPair = (!TextNormalizer.shortStopWords.contains(w1) && w1.count >= 4)
            || (!TextNormalizer.shortStopWords.contains(w2) && w2.count >= 4)
        guard meaningfulPair else { return nil }

        let curPage = currentPageIndex
        let searchStart = max(currentIndex + 2, startAfter + 1)
        let searchEnd = min(tokens.count - 1, currentIndex + 140)
        let hasForwardRange = (searchStart <= searchEnd)
        let allowArtResync = speechTolerance != .standard

        // 1) İleri yönde 3'lü ardışık kelime (trigram) — önce aynı sayfa, sonra sayfa sınırı onaylı sonraki sayfa
        if hasForwardRange, let w0 = w0 {
            let triThreshold = requireStrongTrigramOnly ? 0.84 : 0.77
            let triStart = max(searchStart, 2)
            if triStart <= searchEnd {
                var crossPageHit: Int?
                for idx in triStart...searchEnd {
                    let p = tokens[idx].pageIndex
                    guard p == curPage || p == curPage + 1 else { continue }
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= triThreshold else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    guard s1 >= triThreshold else { continue }
                    let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArtResync)
                    if s0 >= triThreshold {
                        let avg = (s0 + s1 + s2) / 3.0
                        if p == curPage {
                            return idx
                        } else if crossPageHit == nil,
                                  isPageTransitionAllowed(
                                      to: idx,
                                      matchedSpan: 3,
                                      avgConfidence: avg,
                                      spokenWords: [w0, w1, w2],
                                      effectiveLookahead: effectiveLookahead
                                  ) {
                            crossPageHit = idx
                        }
                    }
                }
                if let hit = crossPageHit {
                    return hit
                }
            }
        }

        // 2) Korumalı geri dönüş (-35...-1) — yalnızca RepeatedWordDisambiguator + sayfa sınırı onaylı 3'lü trigram
        if let w0 = w0, currentIndex >= 3 {
            let backStart = max(2, currentIndex - 35)
            let backEnd = min(tokens.count - 1, currentIndex - 1)
            if backStart <= backEnd {
                for idx in stride(from: backEnd, through: backStart, by: -1) {
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= 0.88 else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    guard s1 >= 0.88 else { continue }
                    let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArtResync)
                    if s0 >= 0.88 {
                        let avg = (s0 + s1 + s2) / 3.0
                        if repeatDisambiguator.isBackwardCandidateAllowed(
                            targetIndex: idx,
                            matchedSpan: 3,
                            currentIndex: currentIndex,
                            spokenTriplet: [w0, w1, w2]
                        ),
                           isPageTransitionAllowed(
                               to: idx,
                               matchedSpan: 3,
                               avgConfidence: avg,
                               spokenWords: [w0, w1, w2],
                               effectiveLookahead: effectiveLookahead
                           ) {
                            return idx
                        }
                    }
                }
            }
        }

        if requireStrongTrigramOnly || !hasForwardRange {
            return nil
        }

        // 3) İleri yönde yüksek güvenli 2'li anlamlı kelime (bigram) — yalnızca aynı sayfa (veya sayfa sonu geçişi)
        if !TextNormalizer.shortStopWords.contains(w1) && !TextNormalizer.shortStopWords.contains(w2)
            && w1.count >= 4 && w2.count >= 4 {
            let biStart = max(searchStart, 1)
            if biStart <= searchEnd {
                for idx in biStart...searchEnd {
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= 0.84 else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    if s1 >= 0.84 {
                        let avg = (s1 + s2) / 2.0
                        if isPageTransitionAllowed(
                            to: idx,
                            matchedSpan: 2,
                            avgConfidence: avg,
                            spokenWords: [w1, w2],
                            effectiveLookahead: effectiveLookahead
                        ) {
                            return idx
                        }
                    }
                }
            }
        }

        return nil
    }

    /// O(1) ters indeks + ikili arama ile belirli indeks aralığındaki tam kelime konumlarını döndürür.
    private func indexedPositions(for normalizedWord: String, in range: ClosedRange<Int>) -> [Int] {
        guard let positions = invertedWordIndex[normalizedWord], !positions.isEmpty else { return [] }
        var lo = 0
        var hi = positions.count
        while lo < hi {
            let mid = (lo + hi) >> 1
            if positions[mid] < range.lowerBound {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        var result: [Int] = []
        var i = lo
        while i < positions.count && positions[i] <= range.upperBound {
            result.append(positions[i])
            i += 1
        }
        return result
    }

    private func commitAdvance(
        to matchedIndex: Int,
        matchedSpan: Int = 1,
        wasWideResync: Bool = false,
        confidence: Double = 1.0,
        now: Date = Date()
    ) -> WordMatchUpdate? {
        if !wasWideResync && matchedIndex < currentIndex {
            return nil
        }

        var skipped: [Int] = []
        let advancedCount: Int
        if matchedIndex >= currentIndex {
            let firstMatchedIndex = max(currentIndex, matchedIndex - (matchedSpan - 1))
            if firstMatchedIndex > currentIndex {
                for idx in currentIndex..<firstMatchedIndex {
                    skipped.append(idx)
                }
            }
            if wasWideResync {
                advancedCount = max(1, (matchedIndex - firstMatchedIndex) + 1)
            } else {
                advancedCount = min(5, max(1, (matchedIndex - currentIndex) + 1))
            }
        } else {
            advancedCount = 0
        }
        repeatDisambiguator.recordConsumed(index: matchedIndex)
        currentIndex = min(tokens.count, matchedIndex + 1)
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        lastAdvanceTimestamp = now
        firstUnmatchedSpeechTimestamp = nil
        lastUnmatchedSpeechTimestamp = nil
        offTextUnmatchedWordsCount = 0
        lastOffTextMeaningfulSignature = ""
        lastConsumedSegmentTail = []
        trackingState = .tracking

        return WordMatchUpdate(
            newWordIndex: matchedIndex,
            newlyAdvancedCount: advancedCount,
            newlySkippedIndices: skipped,
            wasWideResync: wasWideResync,
            confidence: confidence
        )
    }
}
