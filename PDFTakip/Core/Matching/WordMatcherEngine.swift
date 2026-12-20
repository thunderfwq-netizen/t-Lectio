import Foundation

enum SpeechTrackingState: Equatable {
    case tracking
    case recoveringFromStall
    case offTextSpeech
}

enum TranscriptSource: String, Equatable {
    case deepgram
    case appleSpeech
    case appleAnalyzer
    case simulation
    case unknown
}

struct WordMatchUpdate {
    let newWordIndex: Int
    let newlyAdvancedCount: Int
    let newlySkippedIndices: [Int]
    let wasWideResync: Bool
    let confidence: Double
}

final class WordMatcherEngine {
    private var tokens: [WordToken] = []
    private(set) var currentIndex: Int = 0
    private var lookaheadWindow: Int = 8
    private var classroomMode: Bool = true
    private var wideResyncEnabled: Bool = true
    private var speechTolerance: SpeechToleranceProfile = .articulatory
    private var toleranceTuning: SpeechToleranceTuning? = nil
    private var localeIdentifier: String = "tr_TR"
    private let similarityThreshold: Double = 0.75

    // O(1) hızlı konum kurtarma için belge yüklendiğinde bir kez oluşturulan ters kelime indeksi
    private var exactWordIndexMap: [String: [Int]] = [:]

    // Aynı partial akışının tekrar tekrar tetiklenmesini engellemek için son tüketilen kuyruk
    private var lastProcessedTail: [String] = []
    private var unmatchedStreak: Int = 0
    private var speakerTracker = SpeakerArticulationTracker()

    // 3+ kelime ileriye tek kelimeyle ani/yanlış sıçramaları önlemek için 2 adımlı doğrulama tamponu
    private var pendingFarJumpIndex: Int?
    private var pendingFarJumpAge: Int = 0

    // 5 saniyelik ses-aktif takılma kurtarma ve PDF dışı konuşma (off-text) tespiti
    private var lastAdvanceTimestamp: Date?
    private var firstUnmatchedSpeechTimestamp: Date?
    private let stallThresholdSeconds: TimeInterval = 5.0

    private(set) var trackingState: SpeechTrackingState = .tracking
    private(set) var rejectedFalseMatchesCount: Int = 0
    private(set) var lastMatchLatencyMs: Double = 0.0
    private(set) var averageMatchLatencyMs: Double = 0.0
    private(set) var rollingMatchConfidence: Double = 1.0
    private(set) var cacheHitCount: Int = 0
    private(set) var partialJumpGuardsCount: Int = 0
    private var similarityCache: [String: Double] = [:]
    private static let maxSimilarityCacheEntries = 512

    var activeSpeakerProfile: ActiveSpeakerArticulationProfile {
        speakerTracker.activeProfile
    }

    func configure(
        tokens: [WordToken],
        startIndex: Int = 0,
        lookaheadWindow: Int = 8,
        classroomMode: Bool = true,
        wideResyncEnabled: Bool = true,
        speechTolerance: SpeechToleranceProfile = .articulatory,
        toleranceTuning: SpeechToleranceTuning? = nil,
        localeIdentifier: String = "tr_TR"
    ) {
        self.tokens = tokens
        self.currentIndex = max(0, min(startIndex, max(0, tokens.count - 1)))
        self.classroomMode = classroomMode
        self.wideResyncEnabled = wideResyncEnabled
        self.speechTolerance = speechTolerance
        self.toleranceTuning = toleranceTuning
        self.lookaheadWindow = max(6, min(lookaheadWindow, 14))
        self.localeIdentifier = localeIdentifier
        self.lastProcessedTail = []
        self.unmatchedStreak = 0
        self.pendingFarJumpIndex = nil
        self.pendingFarJumpAge = 0
        self.lastAdvanceTimestamp = nil
        self.firstUnmatchedSpeechTimestamp = nil
        self.trackingState = .tracking
        self.speakerTracker.reset()
        self.similarityCache.removeAll(keepingCapacity: true)

        // O(1) ters kelime indeksini kur (yalnızca belge değiştiğinde 1 kez çalışır)
        var map: [String: [Int]] = [:]
        map.reserveCapacity(min(tokens.count, 4096))
        for (idx, token) in tokens.enumerated() where !token.normalizedText.isEmpty {
            map[token.normalizedText, default: []].append(idx)
        }
        self.exactWordIndexMap = map
    }

    func updateOptions(
        lookahead: Int,
        classroomMode: Bool,
        wideResyncEnabled: Bool,
        speechTolerance: SpeechToleranceProfile? = nil,
        toleranceTuning: SpeechToleranceTuning? = nil
    ) {
        self.lookaheadWindow = max(6, min(lookahead, 14))
        self.classroomMode = classroomMode
        self.wideResyncEnabled = wideResyncEnabled
        if let speechTolerance {
            self.speechTolerance = speechTolerance
        }
        if let toleranceTuning {
            self.toleranceTuning = toleranceTuning
        }
        self.similarityCache.removeAll(keepingCapacity: true)
    }

    func jump(to index: Int) {
        guard !tokens.isEmpty else { return }
        currentIndex = max(0, min(index, tokens.count - 1))
        lastProcessedTail = []
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        lastAdvanceTimestamp = nil
        firstUnmatchedSpeechTimestamp = nil
        trackingState = .tracking
    }

    func resetTranscriptBuffer() {
        lastProcessedTail = []
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        firstUnmatchedSpeechTimestamp = nil
        trackingState = .tracking
    }

    func trimTransientCaches() {
        similarityCache.removeAll(keepingCapacity: false)
    }

    func notifyAudioDiscontinuity() {
        lastProcessedTail = []
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        if trackingState == .tracking {
            trackingState = .recoveringFromStall
        }
    }

    /// Ham benzerlik ile seçili profildeki peltek/harf yutma artikülatör benzerliğini
    /// hızlı uzunluk ön-elemesiyle birleştirir (gereksiz DP hesaplamasını önler).
    private func effectiveSimilarity(
        spoken: String,
        target: String,
        allowArticulatory: Bool
    ) -> Double {
        if spoken == target { return 1.0 }
        guard !spoken.isEmpty, !target.isEmpty else { return 0.0 }

        let minLen = min(spoken.count, target.count)
        let maxLen = max(spoken.count, target.count)
        if Double(minLen) / Double(maxLen) < 0.44 {
            return 0.0
        }

        let cacheKey = allowArticulatory ? "\(spoken)|\(target)|1" : "\(spoken)|\(target)|0"
        if let cached = similarityCache[cacheKey] {
            cacheHitCount += 1
            return cached
        }

        let rawSim = TextNormalizer.similarity(spoken, target)
        if rawSim >= 0.92 || !allowArticulatory {
            return rawSim
        }

        if let tuning = toleranceTuning {
            if !tuning.letterConfusionEnabled && !tuning.mispronunciationEnabled {
                return rawSim
            }
            if !tuning.letterConfusionEnabled {
                if spoken.count >= 4 && target.count >= 4 {
                    let phonSim = TextNormalizer.phoneticSimilarity(spoken, target)
                    return phonSim >= 0.80 ? max(rawSim, phonSim * 0.92) : rawSim
                }
                return rawSim
            }
        } else if speechTolerance == .standard {
            if spoken.count >= 4 && target.count >= 4 {
                let phonSim = TextNormalizer.phoneticSimilarity(spoken, target)
                return phonSim >= 0.80 ? max(rawSim, phonSim * 0.92) : rawSim
            }
            return rawSim
        }

        let artSim = SpeechArticulationEngine.similarity(
            spoken: spoken,
            target: target,
            profile: speechTolerance,
            speakerProfile: speakerTracker.activeProfile
        )
        let finalSim = max(rawSim, artSim)
        if similarityCache.count >= Self.maxSimilarityCacheEntries {
            similarityCache.removeAll(keepingCapacity: true)
        }
        similarityCache[cacheKey] = finalSim
        return finalSim
    }

    /// Sıralı indeks dizisinden verilen kapalı aralıktaki [lower...upper] konumları ikili arama (O(log n)) ile döndürür.
    private func indexedPositions(for word: String, in range: ClosedRange<Int>) -> ArraySlice<Int> {
        guard let positions = exactWordIndexMap[word], !positions.isEmpty else { return [] }
        // Alt sınır (lower bound)
        var lo = 0
        var hi = positions.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if positions[mid] < range.lowerBound {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        let startIdx = lo
        if startIdx >= positions.count || positions[startIdx] > range.upperBound {
            return []
        }
        // Üst sınır (upper bound)
        hi = positions.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if positions[mid] <= range.upperBound {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        return positions[startIdx..<lo]
    }

    /// Gerçek zamanlı gelen partial veya final konuşma metnini ileri bakış penceresiyle eşleştirir.
    /// İmleç ses olduğu halde 5 saniye boyunca hareket etmezse O(1) indeks + kademeli tarama ile kaldığı yerden arar;
    /// eşleşme bulunamazsa PDF dışı konuşma (offTextSpeech) durumuna geçer ve metne dönülünce anında devam eder.
    func processTranscript(
        _ transcript: String,
        isFinal: Bool = true,
        source: TranscriptSource = .unknown,
        now: Date = Date()
    ) -> WordMatchUpdate? {
        _ = source
        let t0 = CFAbsoluteTimeGetCurrent()
        let result = processTranscriptCore(transcript, isFinal: isFinal, now: now)
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
        lastMatchLatencyMs = elapsedMs
        averageMatchLatencyMs = averageMatchLatencyMs == 0 ? elapsedMs : (0.25 * elapsedMs + 0.75 * averageMatchLatencyMs)
        if let res = result {
            rollingMatchConfidence = 0.30 * res.confidence + 0.70 * rollingMatchConfidence
        }
        return result
    }

    private func processTranscriptCore(_ transcript: String, isFinal: Bool = true, now: Date = Date()) -> WordMatchUpdate? {
        guard !tokens.isEmpty, currentIndex < tokens.count else { return nil }

        let spokenWords = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        guard !spokenWords.isEmpty else { return nil }

        let recentSpoken = Array(spokenWords.suffix(4))
        let isDuplicateTail = (recentSpoken == lastProcessedTail)
        if isDuplicateTail {
            let activeStallDelay = toleranceTuning?.offTextDelaySeconds ?? stallThresholdSeconds
            let fastDelay = min(2.35, max(1.0, activeStallDelay * 0.47))
            if let lastAdv = lastAdvanceTimestamp, now.timeIntervalSince(lastAdv) >= fastDelay {
                if let fastHit = attemptFastIndexedTrigramRecovery(recentSpoken: recentSpoken, isFinal: isFinal) {
                    return commitAdvance(to: fastHit.index, matchedSpan: 3, wasWideResync: true, confidence: fastHit.confidence, now: now)
                }
            }
            let anchor = lastAdvanceTimestamp ?? firstUnmatchedSpeechTimestamp ?? now
            if isFinal && now.timeIntervalSince(anchor) >= activeStallDelay {
                return evaluateStallRecoveryOrOffText(recentSpoken: recentSpoken, now: now)
            }
            return nil
        }
        lastProcessedTail = recentSpoken

        let effectiveLookahead = classroomMode ? max(lookaheadWindow, 14) : lookaheadWindow
        let windowEnd = min(tokens.count - 1, currentIndex + effectiveLookahead)
        guard currentIndex <= windowEnd else { return nil }

        let lastWord = recentSpoken[recentSpoken.count - 1]
        let prevWord: String? = recentSpoken.count >= 2 ? recentSpoken[recentSpoken.count - 2] : nil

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
                    if sim >= 0.78 {
                        speakerTracker.observeConfirmedMatch(spoken: lastWord, target: targetWord)
                        return commitAdvance(to: nextIdx, matchedSpan: 2, confidence: min(1.0, sim), now: now)
                    }
                }
            }
            pendingFarJumpAge += 1
            if pendingFarJumpAge >= 2 {
                pendingFarJumpIndex = nil
                pendingFarJumpAge = 0
            }
        }

        // 1. Öncelik: Ardışık 2 kelime (bigram) eşleşmesi -> Uzak sıçramalarda (4+ kelime) daha sıkı eşik uygular
        if let prev = prevWord, max(1, currentIndex) <= windowEnd {
            var bestBigramTarget: Int?
            var bestBigramScore: Double = 0.0
            let baseBiThreshold = (speechTolerance == .maximum) ? 0.72 : similarityThreshold
            let allowArtPrev = speechTolerance != .standard && !TextNormalizer.shortStopWords.contains(prev)
            let allowArtLast = speechTolerance != .standard && !TextNormalizer.shortStopWords.contains(lastWord)
            let hasMeaningfulBigramWord = (!TextNormalizer.shortStopWords.contains(prev) && prev.count >= 4)
                || (!TextNormalizer.shortStopWords.contains(lastWord) && lastWord.count >= 4)

            for candidate in max(1, currentIndex)...windowEnd {
                let distance = candidate - currentIndex
                if distance >= 4 && !hasMeaningfulBigramWord {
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

                let targetB = tokens[candidate].normalizedText
                let simB = effectiveSimilarity(spoken: lastWord, target: targetB, allowArticulatory: allowArtLast)
                guard simB >= requiredBiThreshold else { continue }

                let targetA = tokens[candidate - 1].normalizedText
                let simA = effectiveSimilarity(spoken: prev, target: targetA, allowArticulatory: allowArtPrev)
                guard simA >= requiredBiThreshold else { continue }

                let proximityBonus = 1.0 - (Double(distance) * 0.035)
                let score = ((simA + simB) / 2.0) * proximityBonus
                if score > bestBigramScore {
                    bestBigramScore = score
                    bestBigramTarget = candidate
                }
            }

            if let target = bestBigramTarget, target >= currentIndex {
                speakerTracker.observeConfirmedMatch(spoken: prev, target: tokens[target - 1].normalizedText)
                speakerTracker.observeConfirmedMatch(spoken: lastWord, target: tokens[target].normalizedText)
                return commitAdvance(to: target, matchedSpan: 2, confidence: min(1.0, bestBigramScore), now: now)
            }
        }

        // 1.5 Öncelik: Ultra-Hızlı Canlı Ön-Ek Eşleşmesi (uzun Türkçe kelimede konuşma bitmeden anlık yakalama)
        if lastWord.count >= 4 {
            let expectedNext = tokens[currentIndex].normalizedText
            if expectedNext.count >= 5 && expectedNext.hasPrefix(lastWord) {
                return commitAdvance(to: currentIndex, matchedSpan: 1, confidence: 0.86, now: now)
            }
        }

        // 2. Öncelik: Tek kelime eşleşmesi (anında en fazla 2 adım; 3+ adım 2. kelime doğrulamalı)
        let isStopWord = TextNormalizer.shortStopWords.contains(lastWord) || lastWord.count <= 2
        let immediateSingleMaxJump: Int = {
            if isStopWord { return 1 }
            if let tuning = toleranceTuning {
                return tuning.wordSkipResilienceEnabled ? max(1, min(4, tuning.maxSkippedWords)) : 1
            }
            return 2
        }()
        let scanEnd = min(windowEnd, currentIndex + (isStopWord ? 1 : lookaheadWindow))
        let maxArticulatoryDist: Int = {
            switch speechTolerance {
            case .standard: return 2
            case .articulatory: return 3
            case .maximum: return 4
            }
        }()

        var bestImmediateTarget: Int?
        var bestImmediateScore: Double = 0.0
        var bestFarCandidate: Int?
        var bestFarScore: Double = 0.0

        for candidate in currentIndex...scanEnd {
            let targetWord = tokens[candidate].normalizedText
            if targetWord.isEmpty { continue }

            let distFromCursor = candidate - currentIndex
            let allowArt = !isStopWord && distFromCursor <= maxArticulatoryDist
            let sim = effectiveSimilarity(spoken: lastWord, target: targetWord, allowArticulatory: allowArt)

            let baseThreshold: Double
            if let tuning = toleranceTuning {
                if targetWord.count >= 6 && candidate == currentIndex {
                    baseThreshold = max(0.65, tuning.strictnessLevel - 0.06)
                } else {
                    baseThreshold = tuning.strictnessLevel
                }
            } else if targetWord.count >= 6 && candidate == currentIndex {
                baseThreshold = (speechTolerance == .maximum) ? 0.68 : 0.70
            } else {
                baseThreshold = (speechTolerance == .maximum) ? 0.72 : similarityThreshold
            }
            let requiredThreshold = isStopWord ? 0.95 : baseThreshold

            guard sim >= requiredThreshold else { continue }

            if distFromCursor <= immediateSingleMaxJump {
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
            } else {
                rejectedFalseMatchesCount += 1
            }
        }

        if let target = bestImmediateTarget {
            let dist = target - currentIndex
            // Geçici (partial) transkriptte 2+ kelimelik tekil sıçrama için daha yüksek güven eşiği iste
            if !isFinal && dist >= 2 && bestImmediateScore < 0.84 {
                partialJumpGuardsCount += 1
            } else {
                speakerTracker.observeConfirmedMatch(spoken: lastWord, target: tokens[target].normalizedText)
                return commitAdvance(to: target, matchedSpan: 1, confidence: min(1.0, max(0.70, bestImmediateScore)), now: now)
            }
        }

        if let farCandidate = bestFarCandidate {
            if isFinal {
                pendingFarJumpIndex = farCandidate
                pendingFarJumpAge = 0
            } else {
                partialJumpGuardsCount += 1
            }
            rejectedFalseMatchesCount += 1
        }

        // 2.8 Öncelik: Hızlı O(1) Ters İndeks 3-Kelime (Trigram) Kurtarma (~2 sn, ileri & geri, çelişki korumalı)
        let activeStallDelay = toleranceTuning?.offTextDelaySeconds ?? stallThresholdSeconds
        let fastRecoveryDelay = min(2.35, max(1.0, activeStallDelay * 0.47))
        if let lastAdv = lastAdvanceTimestamp, now.timeIntervalSince(lastAdv) >= fastRecoveryDelay {
            if let fastHit = attemptFastIndexedTrigramRecovery(recentSpoken: recentSpoken, isFinal: isFinal) {
                return commitAdvance(
                    to: fastHit.index,
                    matchedSpan: 3,
                    wasWideResync: true,
                    confidence: fastHit.confidence,
                    now: now
                )
            }
        }

        // 3. Öncelik (Sınıf / Uzak Ses Kurtarma): geçici (partial) dalgalanmalarda erken sıçramayı önle
        if isFinal && wideResyncEnabled && recentSpoken.count >= 2 {
            let meaningfulCount = recentSpoken.filter {
                !TextNormalizer.shortStopWords.contains($0) && $0.count >= 4
            }.count
            if meaningfulCount >= 2 {
                unmatchedStreak += 1
                // Güçlü 3'lü trigram ilk eşleşmeyen final pakette bile O(1) hızında yakalanabilir
                if unmatchedStreak == 1 && recentSpoken.count >= 3,
                   let fastHit = attemptFastIndexedTrigramRecovery(recentSpoken: recentSpoken, isFinal: true) {
                    return commitAdvance(
                        to: fastHit.index,
                        matchedSpan: 3,
                        wasWideResync: true,
                        confidence: fastHit.confidence,
                        now: now
                    )
                }
                if unmatchedStreak >= 2 {
                    if let resyncTarget = attemptWideResync(
                        recentSpoken: recentSpoken,
                        startAfter: windowEnd,
                        requireStrongTrigramOnly: unmatchedStreak < 4
                    ) {
                        return commitAdvance(to: resyncTarget, matchedSpan: 2, wasWideResync: true, confidence: 0.85, now: now)
                    }
                }
            }
        }

        // 4. Öncelik: 5 Saniyelik Ses-Aktif Takılma Kurtarma ve PDF Dışı Konuşma (Off-Text) Tespiti
        guard isFinal else { return nil }
        return evaluateStallRecoveryOrOffText(recentSpoken: recentSpoken, now: now)
    }

    /// O(1) ters kelime indeksi üzerinden ileri (0...+220) ve geri (-80...-1) bölgelerde
    /// 3 kelimelik (trigram) hızlı kurtarma yapar. Çelişki korumaları:
    /// - En az 2 anlamlı (stop-word olmayan, 4+ harf) kelime şartı
    /// - Partial (isFinal: false) akışta daha sıkı eşik (%85) ve belirsiz çift uzak eşleşmede erteleme
    /// - Çoklu eşleşmelerde ileri yön önceliği + yakınlık ağırlıklı en iyi aday seçimi
    private func attemptFastIndexedTrigramRecovery(
        recentSpoken: [String],
        isFinal: Bool
    ) -> (index: Int, confidence: Double)? {
        guard recentSpoken.count >= 3, currentIndex < tokens.count else { return nil }
        let n = recentSpoken.count
        let w0 = recentSpoken[n - 3]
        let w1 = recentSpoken[n - 2]
        let w2 = recentSpoken[n - 1]

        let meaningfulCount = [w0, w1, w2].filter {
            !TextNormalizer.shortStopWords.contains($0) && $0.count >= 4
        }.count
        guard meaningfulCount >= 2 else { return nil }

        let allowArt = speechTolerance != .standard
        let minSim: Double = isFinal ? 0.82 : 0.85

        var candidates: [(index: Int, confidence: Double, rankScore: Double, isForward: Bool, distance: Int)] = []

        // İleri O(1) adayları (0...+220)
        let fwdEnd = min(tokens.count - 1, currentIndex + 220)
        if currentIndex <= fwdEnd {
            let fwdHits = indexedPositions(for: w2, in: currentIndex...fwdEnd)
            for idx in fwdHits where idx >= 2 {
                let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                guard s1 >= minSim else { continue }
                let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                guard s0 >= minSim else { continue }
                let avg = (1.0 + s1 + s0) / 3.0
                let dist = idx - currentIndex
                let rank = avg + 0.04 - (Double(dist) * 0.0005)
                candidates.append((idx, avg, rank, true, dist))
            }
        }

        // Geri O(1) adayları (-80...-1)
        if currentIndex >= 3 {
            let backStart = max(2, currentIndex - 80)
            let backEnd = min(tokens.count - 1, currentIndex - 1)
            if backStart <= backEnd {
                let backHits = indexedPositions(for: w2, in: backStart...backEnd)
                for idx in backHits where idx >= 2 {
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                    guard s1 >= minSim else { continue }
                    let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                    guard s0 >= minSim else { continue }
                    let avg = (1.0 + s1 + s0) / 3.0
                    let dist = currentIndex - idx
                    let rank = avg - (Double(dist) * 0.0007)
                    candidates.append((idx, avg, rank, false, dist))
                }
            }
        }

        guard !candidates.isEmpty else { return nil }
        candidates.sort { $0.rankScore > $1.rankScore }
        let best = candidates[0]

        // Belirsiz tekrarlayan uzak kalıp koruması: partial akışta 2+ uzak aday çok yakınsa isFinal'i bekle
        if !isFinal && candidates.count >= 2 && best.distance > 35 {
            let second = candidates[1]
            if abs(best.rankScore - second.rankScore) < 0.03 {
                partialJumpGuardsCount += 1
                return nil
            }
        }

        return (best.index, best.confidence)
    }

    /// Ses geldiği halde imleç 5 saniye boyunca hareket etmediyse O(1) indeks + kademeli tarama yapar.
    private func evaluateStallRecoveryOrOffText(recentSpoken: [String], now: Date) -> WordMatchUpdate? {
        if lastAdvanceTimestamp == nil {
            lastAdvanceTimestamp = now
        }
        if firstUnmatchedSpeechTimestamp == nil {
            firstUnmatchedSpeechTimestamp = now
        }

        let elapsedSinceAdvance = now.timeIntervalSince(lastAdvanceTimestamp ?? now)
        let activeStallDelay = toleranceTuning?.offTextDelaySeconds ?? stallThresholdSeconds
        guard elapsedSinceAdvance >= activeStallDelay else {
            return nil
        }

        let hasMeaningfulWord = recentSpoken.contains {
            !TextNormalizer.shortStopWords.contains($0) && $0.count >= 4
        }
        guard hasMeaningfulWord else {
            trackingState = .offTextSpeech
            return nil
        }

        if trackingState == .tracking {
            trackingState = .recoveringFromStall
        }

        if let recovered = attemptStallRecoveryFromCursor(recentSpoken: recentSpoken) {
            return commitAdvance(
                to: recovered.index,
                matchedSpan: recovered.span,
                wasWideResync: true,
                confidence: recovered.confidence,
                now: now
            )
        }

        trackingState = .offTextSpeech
        return nil
    }

    /// Kaldığı yerden (`currentIndex`) başlayarak:
    /// 0) O(1) ters kelime indeksi ile milisaniye altı tam eşleşme hızlı yolu
    /// 1) Yakın ileri (0...+35) bigram veya benzersiz ayırt edici tek kelime
    /// 2) Geniş ileri (+36...+220) trigram / anlamlı bigram
    /// 3) Yakın geri (-80...-1) güçlü trigram / anlamlı bigram
    private func attemptStallRecoveryFromCursor(recentSpoken: [String]) -> (index: Int, span: Int, confidence: Double)? {
        guard !recentSpoken.isEmpty, currentIndex < tokens.count else { return nil }

        let allowArt = speechTolerance != .standard
        let wLast = recentSpoken[recentSpoken.count - 1]
        let wPrev: String? = recentSpoken.count >= 2 ? recentSpoken[recentSpoken.count - 2] : nil
        let wPrev2: String? = recentSpoken.count >= 3 ? recentSpoken[recentSpoken.count - 3] : nil
        let isLastMeaningful = wLast.count >= 4 && !TextNormalizer.shortStopWords.contains(wLast)

        // HIZLI YOL (O(1) Ters İndeks): Doğrudan tam kelime eşleşmelerini döngüsüz kontrol et
        let fastForwardEnd = min(tokens.count - 1, currentIndex + 220)
        if currentIndex <= fastForwardEnd {
            let exactHits = indexedPositions(for: wLast, in: currentIndex...fastForwardEnd)
            if !exactHits.isEmpty {
                // Önce 2-3 kelimelik bağlamla doğrula
                if let prev = wPrev {
                    for idx in exactHits where idx >= 1 {
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        if s1 >= 0.78 {
                            if idx - currentIndex <= 35 || (!TextNormalizer.shortStopWords.contains(prev) && isLastMeaningful) {
                                return (idx, 2, (1.0 + s1) / 2.0)
                            }
                            if let prev2 = wPrev2, idx >= 2 {
                                let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                                if s0 >= 0.78 {
                                    return (idx, 3, (1.0 + s1 + s0) / 3.0)
                                }
                            }
                        }
                    }
                }
                // Yakın 25 kelimede benzersiz 5+ harfli tek kelime tam eşleşmesi
                if wLast.count >= 5 && isLastMeaningful {
                    let nearEnd = min(tokens.count - 1, currentIndex + 25)
                    let nearHits = exactHits.filter { $0 <= nearEnd }
                    if nearHits.count == 1, let onlyIdx = nearHits.first {
                        return (onlyIdx, 1, 0.96)
                    }
                }
            }
        }

        // BÖLGE 1A: Yakın ileri bigram (currentIndex ... +35) — peltek / harf yutma dahil, son-kelime kısa devreli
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
                let prox = 1.0 - (Double(idx - currentIndex) * 0.005)
                let score = avg * prox
                if score > bestScore {
                    bestScore = score
                    bestIdx = idx
                }
            }
            if let idx = bestIdx {
                return (idx, 2, min(0.95, bestScore))
            }
        }

        // BÖLGE 1B: Yakın ileri benzersiz ayırt edici tek kelime (currentIndex ... +25)
        let uniqueZoneEnd = min(tokens.count - 1, currentIndex + 25)
        if wLast.count >= 5 && isLastMeaningful && currentIndex <= uniqueZoneEnd {
            var uniqueMatch: (Int, Double)?
            var matchCount = 0
            for idx in currentIndex...uniqueZoneEnd {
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

        // BÖLGE 2: Geniş ileri (+36 ... +220) — trigram veya anlamlı bigram
        let zone2Start = min(tokens.count - 1, currentIndex + 36)
        let zone2End = min(tokens.count - 1, currentIndex + 220)
        if zone2Start <= zone2End && currentIndex + 36 < tokens.count {
            if let prev2 = wPrev2, let prev = wPrev {
                let triStart = max(2, zone2Start)
                if triStart <= zone2End {
                    for idx in triStart...zone2End {
                        let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                        guard s2 >= 0.78 else { continue }
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        guard s1 >= 0.78 else { continue }
                        let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                        if s0 >= 0.78 {
                            return (idx, 3, (s0 + s1 + s2) / 3.0)
                        }
                    }
                }
            }

            if let prev = wPrev,
               !TextNormalizer.shortStopWords.contains(prev),
               isLastMeaningful,
               prev.count >= 4 {
                let biStart = max(1, zone2Start)
                if biStart <= zone2End {
                    for idx in biStart...zone2End {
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

        // BÖLGE 3: Yakın geri (-80 ... -1) — okuyucu bir önceki cümleye döndüyse
        if currentIndex >= 2 {
            let backStart = max(2, currentIndex - 80)
            let backEnd = min(tokens.count - 1, currentIndex - 1)
            if let prev2 = wPrev2, let prev = wPrev, backStart <= backEnd {
                for idx in stride(from: backEnd, through: backStart, by: -1) {
                    let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                    guard s2 >= 0.82 else { continue }
                    let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                    guard s1 >= 0.82 else { continue }
                    let s0 = effectiveSimilarity(spoken: prev2, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArt)
                    if s0 >= 0.82 {
                        return (idx, 3, (s0 + s1 + s2) / 3.0)
                    }
                }
            }
            if let prev = wPrev,
               !TextNormalizer.shortStopWords.contains(prev),
               isLastMeaningful,
               prev.count >= 4 {
                let biBackStart = max(1, currentIndex - 80)
                if biBackStart <= backEnd {
                    for idx in stride(from: backEnd, through: biBackStart, by: -1) {
                        let s2 = effectiveSimilarity(spoken: wLast, target: tokens[idx].normalizedText, allowArticulatory: allowArt)
                        guard s2 >= 0.88 else { continue }
                        let s1 = effectiveSimilarity(spoken: prev, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArt)
                        if s1 >= 0.88 {
                            return (idx, 2, (s1 + s2) / 2.0)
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
        requireStrongTrigramOnly: Bool
    ) -> Int? {
        let w2 = recentSpoken[recentSpoken.count - 1]
        let w1 = recentSpoken[recentSpoken.count - 2]
        let w0: String? = recentSpoken.count >= 3 ? recentSpoken[recentSpoken.count - 3] : nil

        let meaningfulPair = (!TextNormalizer.shortStopWords.contains(w1) && w1.count >= 4)
            || (!TextNormalizer.shortStopWords.contains(w2) && w2.count >= 4)
        guard meaningfulPair else { return nil }

        let searchStart = max(currentIndex + 2, startAfter + 1)
        let searchEnd = min(tokens.count - 1, currentIndex + 140)
        let hasForwardRange = (searchStart <= searchEnd)
        let allowArtResync = speechTolerance != .standard

        // 1) İleri yönde 3'lü ardışık kelime (trigram) ara
        if hasForwardRange, let w0 = w0 {
            let triThreshold = requireStrongTrigramOnly ? 0.84 : 0.77
            let triStart = max(searchStart, 2)
            if triStart <= searchEnd {
                for idx in triStart...searchEnd {
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= triThreshold else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    guard s1 >= triThreshold else { continue }
                    let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArtResync)
                    if s0 >= triThreshold {
                        return idx
                    }
                }
            }
        }

        // 2) İleride bulunamadıysa veya belge sonuna yakınsa geriye dönük (-60...-1) güçlü 3'lü trigram ara
        if let w0 = w0, currentIndex >= 3 {
            let backStart = max(2, currentIndex - 60)
            let backEnd = min(tokens.count - 1, currentIndex - 1)
            if backStart <= backEnd {
                for idx in stride(from: backEnd, through: backStart, by: -1) {
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= 0.84 else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    guard s1 >= 0.84 else { continue }
                    let s0 = effectiveSimilarity(spoken: w0, target: tokens[idx - 2].normalizedText, allowArticulatory: allowArtResync)
                    if s0 >= 0.84 {
                        return idx
                    }
                }
            }
        }

        if requireStrongTrigramOnly || !hasForwardRange {
            return nil
        }

        // 3) İleri yönde yüksek güvenli 2'li anlamlı kelime (bigram) ara
        if !TextNormalizer.shortStopWords.contains(w1) && !TextNormalizer.shortStopWords.contains(w2)
            && w1.count >= 4 && w2.count >= 4 {
            let biStart = max(searchStart, 1)
            if biStart <= searchEnd {
                for idx in biStart...searchEnd {
                    let s2 = effectiveSimilarity(spoken: w2, target: tokens[idx].normalizedText, allowArticulatory: allowArtResync)
                    guard s2 >= 0.84 else { continue }
                    let s1 = effectiveSimilarity(spoken: w1, target: tokens[idx - 1].normalizedText, allowArticulatory: allowArtResync)
                    if s1 >= 0.84 {
                        return idx
                    }
                }
            }
        }

        return nil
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
        currentIndex = min(tokens.count, matchedIndex + 1)
        unmatchedStreak = 0
        pendingFarJumpIndex = nil
        pendingFarJumpAge = 0
        lastAdvanceTimestamp = now
        firstUnmatchedSpeechTimestamp = nil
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
