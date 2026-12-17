import Foundation

/// Konuşmacının oturum içinde gözlemlenen telaffuz örüntüleri (oturum bazlı, hafif adaptif kalibrasyon).
struct ActiveSpeakerArticulationProfile: Equatable {
    var hasRhotacism: Bool = false      // r -> y / l / v / ğ (peltek R)
    var hasSigmatism: Bool = false      // s / ş / z / c / ç -> t / d / f (peltek S/Ş/Z)
    var hasHeavyElision: Bool = false   // sık harf / hece yutma
    var hasLetterConfusion: Bool = false // b-d, p-b, m-n, komşu harf yer değiştirme
}

/// Oturum boyunca doğrulanan eşleşmelerden konuşmacının peltek veya harf yutma eğilimini öğrenir.
/// Her yeni belge/oturumda sıfırlanır; yalnızca 2+ doğrulanmış eşleşme sonrası ilgili ses çiftini hafifçe güçlendirir.
struct SpeakerArticulationTracker {
    private(set) var rhotacismHits: Int = 0
    private(set) var sigmatismHits: Int = 0
    private(set) var elisionHits: Int = 0
    private(set) var letterConfusionHits: Int = 0

    var activeProfile: ActiveSpeakerArticulationProfile {
        ActiveSpeakerArticulationProfile(
            hasRhotacism: rhotacismHits >= 2,
            hasSigmatism: sigmatismHits >= 2,
            hasHeavyElision: elisionHits >= 2,
            hasLetterConfusion: letterConfusionHits >= 2
        )
    }

    mutating func reset() {
        rhotacismHits = 0
        sigmatismHits = 0
        elisionHits = 0
        letterConfusionHits = 0
    }

    mutating func observeConfirmedMatch(spoken: String, target: String) {
        guard spoken.count >= 4, target.count >= 4, spoken != target else { return }

        if target.count - spoken.count >= 2 {
            elisionHits = min(50, elisionHits + 1)
        }

        let targetRCount = target.filter { $0 == "r" }.count
        let spokenRCount = spoken.filter { $0 == "r" }.count
        if targetRCount > spokenRCount {
            let spokenSoftCount = spoken.filter { $0 == "y" || $0 == "l" || $0 == "v" }.count
            let targetSoftCount = target.filter { $0 == "y" || $0 == "l" || $0 == "v" }.count
            if spokenSoftCount > targetSoftCount {
                rhotacismHits = min(50, rhotacismHits + 1)
            }
        }

        let sibilants: Set<Character> = ["s", "ş", "z", "c", "ç"]
        let dentals: Set<Character> = ["t", "d", "f"]
        let targetSib = target.filter { sibilants.contains($0) }.count
        let spokenSib = spoken.filter { sibilants.contains($0) }.count
        if targetSib > spokenSib {
            let spokenDent = spoken.filter { dentals.contains($0) }.count
            let targetDent = target.filter { dentals.contains($0) }.count
            if spokenDent > targetDent {
                sigmatismHits = min(50, sigmatismHits + 1)
            }
        }

        // Ayna harf (b-d, p-b, p-d, m-n) veya komşu harf yer değiştirme (transpozisyon) tespiti
        let sArr = Array(spoken)
        let tArr = Array(target)
        if sArr.count == tArr.count {
            let mirrorSet: [(Character, Character)] = [("b", "d"), ("p", "b"), ("p", "d"), ("m", "n"), ("p", "q"), ("b", "q")]
            var mirrorDiffs = 0
            var swapDetected = false
            for idx in 0..<sArr.count {
                if sArr[idx] != tArr[idx] {
                    if mirrorSet.contains(where: { ($0.0 == sArr[idx] && $0.1 == tArr[idx]) || ($0.1 == sArr[idx] && $0.0 == tArr[idx]) }) {
                        mirrorDiffs += 1
                    }
                    if idx + 1 < sArr.count && sArr[idx] == tArr[idx + 1] && sArr[idx + 1] == tArr[idx] {
                        swapDetected = true
                    }
                }
            }
            if mirrorDiffs >= 1 || swapDetected {
                letterConfusionHits = min(50, letterConfusionHits + 1)
            }
        }
    }
}

/// Peltek okuma (rhotacism, sigmatism, lambdacism) ve harf/hece yutma (elision, günlük Türkçe daralmalar)
/// için çok katmanlı, asimetrik ağırlıklı artikülatör benzerlik motoru.
enum SpeechArticulationEngine {
    private static let weakElidableConsonants: Set<Character> = ["r", "l", "h", "y", "ğ", "n"]
    private static let turkishVowels: Set<Character> = ["a", "e", "ı", "i", "o", "ö", "u", "ü"]

    /// Günlük konuşma ve hızlı okumada sık yutulan Türkçe fiil/ek daralmaları.
    private static let colloquialSuffixMap: [(suffix: String, replacement: String)] = [
        ("iyorum", "iyom"), ("ıyorum", "ıyom"), ("uyorum", "uyom"), ("üyorum", "üyom"),
        ("iyoruz", "iyoz"), ("ıyoruz", "ıyoz"), ("uyoruz", "uyoz"), ("üyoruz", "üyoz"),
        ("iyorsun", "iyon"), ("ıyorsun", "ıyon"), ("uyorsun", "uyon"), ("üyorsun", "üyon"),
        ("iyor", "iyo"), ("ıyor", "ıyo"), ("uyor", "uyo"), ("üyor", "üyo"),
        ("acağım", "cam"), ("eceğim", "cem"), ("acam", "cam"), ("ecem", "cem"),
        ("acaksın", "can"), ("eceksin", "cen"), ("acan", "can"), ("ecen", "cen"),
        ("acağız", "caz"), ("eceğiz", "cez"), ("acaz", "caz"), ("ecez", "cez"),
        ("acak", "cak"), ("ecek", "cek")
    ]

    /// Konuşulan kelime ile PDF'deki hedef kelime arasında peltek/harf yutma toleranslı benzerlik [0.0, 1.0] hesaplar.
    static func similarity(
        spoken: String,
        target: String,
        profile: SpeechToleranceProfile,
        speakerProfile: ActiveSpeakerArticulationProfile = ActiveSpeakerArticulationProfile(),
        tuning: SpeechToleranceTuning = .balanced
    ) -> Double {
        if spoken == target { return 1.0 }
        guard !spoken.isEmpty, !target.isEmpty else { return 0.0 }

        // Standart profilde veya hem harf karıştırma hem telaffuz toleransı kapalıysa yalnızca temel fonetik iskelet kullanılır
        guard profile != .standard, (tuning.letterConfusionEnabled || tuning.mispronunciationEnabled) else {
            return TextNormalizer.phoneticSimilarity(spoken, target)
        }

        // Çok kısa kelimelerde veya aşırı uzunluk farkında yanlış sıçramayı önle
        guard spoken.count >= 3, target.count >= 3 else { return 0.0 }
        if target.count == 3 && spoken.count != 3 { return 0.0 }
        let lengthRatio = Double(spoken.count) / Double(target.count)
        let minRatio = (profile == .maximum) ? 0.46 : 0.52
        guard lengthRatio >= minRatio && lengthRatio <= 1.38 else { return 0.0 }

        // Katman 1: Günlük Türkçe daralma / harf yutma normalizasyonu (örn. "geliyorum" <-> "geliyom", "yapacağım" <-> "yapcam")
        let normSpoken = tuning.mispronunciationEnabled ? normalizeColloquialElision(spoken) : spoken
        let normTarget = tuning.mispronunciationEnabled ? normalizeColloquialElision(target) : target
        let scaleFactor = (profile == .maximum) ? 0.97 : 0.95

        if tuning.mispronunciationEnabled && normSpoken == normTarget && normTarget.count >= 3 {
            return 0.96
        }

        // Katman 2: Asimetrik ağırlıklı artikülatör edit mesafesi (peltek harf değişimleri + yutulan harf indirimi)
        let weightedRaw = weightedArticulatorySimilarity(
            spoken: spoken,
            target: target,
            profile: profile,
            speakerProfile: speakerProfile,
            tuning: tuning
        )
        let weightedColloquial: Double
        if tuning.mispronunciationEnabled && (normSpoken != spoken || normTarget != target) {
            weightedColloquial = weightedArticulatorySimilarity(
                spoken: normSpoken,
                target: normTarget,
                profile: profile,
                speakerProfile: speakerProfile,
                tuning: tuning
            )
        } else {
            weightedColloquial = 0.0
        }

        // Katman 3: Uzun kelimelerde (7+ harf) çoklu harf/hece yutma için sıralı ünsüz iskeleti kontrolü
        let skeletonScore: Double
        if tuning.mispronunciationEnabled && target.count >= 7 && spoken.count >= 4 {
            skeletonScore = elidedConsonantSkeletonScore(spoken: normSpoken, target: normTarget)
        } else {
            skeletonScore = 0.0
        }

        // Katman 4: Uzun kelimelerde kök doğru okunup son 1-2 ek harfi yanlış telaffuz edildiyse (örn. "okuyordu" <-> "okuyorda")
        let rootScore: Double
        if tuning.mispronunciationEnabled && spoken.count >= 5 && target.count >= 5 {
            let sharedPrefix = zip(spoken, target).prefix(while: { $0 == $1 }).count
            let maxLen = max(spoken.count, target.count)
            let ratio = Double(sharedPrefix) / Double(maxLen)
            if sharedPrefix >= 5 && ratio >= 0.68 {
                rootScore = min(0.90, 0.74 + (ratio * 0.16))
            } else {
                rootScore = 0.0
            }
        } else {
            rootScore = 0.0
        }

        let best = max(weightedRaw, weightedColloquial, skeletonScore, rootScore)
        return min(0.98, best * scaleFactor)
    }

    /// Günlük Türkçe ek daralmalarını ve sessiz ğ düşmelerini ortak forma indirger.
    static func normalizeColloquialElision(_ word: String) -> String {
        guard word.count >= 4 else { return word }

        if word == "değil" || word == "deil" || word == "diil" {
            return "diil"
        }
        if word == "birşey" || word == "bişey" || word == "bişi" {
            return "bisey"
        }

        // Sessiz ğ'yi kaldır
        var result = word.filter { $0 != "ğ" }
        guard result.count >= 4 else { return result }

        for entry in colloquialSuffixMap {
            if result.hasSuffix(entry.suffix) && (result.count - entry.suffix.count) >= 2 {
                result = String(result.dropLast(entry.suffix.count)) + entry.replacement
                break
            }
        }
        return result
    }

    /// Asimetrik ağırlıklı artikülatör edit mesafesi:
    /// - Peltek harf dönüşümleri (r<->y/l/v, s/ş/z<->t/d/f, c/ç<->t/d/s) düşük ceza alır.
    /// - Hedef kelimedeki zayıf ünsüzlerin (r, l, h, y, ğ, n) veya kelime içi ünlülerin konuşmada yutulması düşük ceza alır.
    /// - İlgisiz harf değişimleri ve konuşmada fazladan gelen harfler tam ceza (0.95 - 1.0) alır.
    static func weightedArticulatorySimilarity(
        spoken: String,
        target: String,
        profile: SpeechToleranceProfile,
        speakerProfile: ActiveSpeakerArticulationProfile,
        tuning: SpeechToleranceTuning = .balanced
    ) -> Double {
        let sChars = Array(spoken)
        let tChars = Array(target)
        let m = sChars.count
        let n = tChars.count
        guard m > 0, n > 0 else { return 0.0 }

        let elisionDiscount: Double = {
            var base = (profile == .maximum) ? 0.32 : 0.36
            if speakerProfile.hasHeavyElision { base -= 0.04 }
            return base
        }()

        let transpositionCost: Double = {
            var base = (profile == .maximum) ? 0.24 : 0.30
            if speakerProfile.hasLetterConfusion { base -= 0.05 }
            return max(0.16, base)
        }()

        var prevPrev = [Double](repeating: 0.0, count: n + 1)
        var prev = [Double](repeating: 0.0, count: n + 1)
        var curr = [Double](repeating: 0.0, count: n + 1)

        // Hedef kelimenin başından harf yutulması (örn. "herhalde" -> "eralde")
        for j in 1...n {
            let dropped = tChars[j - 1]
            let cost = targetElisionCost(
                droppedChar: dropped,
                isInitial: j == 1,
                baseWeakCost: elisionDiscount
            )
            prev[j] = prev[j - 1] + cost
        }

        for i in 1...m {
            // Konuşmada fazladan harf eklenmesi (insertion) yüksek ceza alır -> yanlış eşleşmeyi önler
            curr[0] = prev[0] + 0.95
            let sc = sChars[i - 1]

            for j in 1...n {
                let tc = tChars[j - 1]
                let subCost = substitutionCost(
                    spoken: sc,
                    target: tc,
                    profile: profile,
                    speakerProfile: speakerProfile,
                    tuning: tuning
                )
                let delFromTargetCost = tuning.mispronunciationEnabled
                    ? targetElisionCost(droppedChar: tc, isInitial: j == 1, baseWeakCost: elisionDiscount)
                    : 0.95
                // Tekrarlanan harf (kekeleme: "kkkitap") veya ünsüz kümesi içine ünlü türemesi ("tren"->"tiren", "spor"->"sıpor")
                let isRepeatedChar = (i > 1 && sc == sChars[i - 2])
                let isEpentheticVowel = tuning.mispronunciationEnabled
                    && turkishVowels.contains(sc)
                    && i > 1 && i < m
                    && !turkishVowels.contains(sChars[i - 2])
                    && !turkishVowels.contains(sChars[i])
                let insInSpokenCost: Double = isRepeatedChar ? 0.30 : (isEpentheticVowel ? (profile == .maximum ? 0.22 : 0.28) : 0.95)

                var best = min(
                    prev[j - 1] + subCost,
                    curr[j - 1] + delFromTargetCost,
                    prev[j] + insInSpokenCost
                )

                // Komşu harf yer değiştirme (Damerau-Levenshtein transpozisyonu: örn. "kitap" <-> "kiatp", "yaprak" <-> "yarpak")
                if tuning.letterConfusionEnabled && i > 1 && j > 1 && sc == tChars[j - 2] && sChars[i - 2] == tc {
                    best = min(best, prevPrev[j - 2] + transpositionCost)
                }

                curr[j] = best
            }
            swap(&prevPrev, &prev)
            swap(&prev, &curr)
        }

        let weightedDistance = prev[n]
        let normalizer = Double(max(m, n))
        return max(0.0, 1.0 - (weightedDistance / normalizer))
    }

    private static func targetElisionCost(
        droppedChar: Character,
        isInitial: Bool,
        baseWeakCost: Double
    ) -> Double {
        if droppedChar == "ğ" { return 0.12 }
        if droppedChar == "h" { return isInitial ? baseWeakCost + 0.06 : baseWeakCost }
        if weakElidableConsonants.contains(droppedChar) {
            return isInitial ? baseWeakCost + 0.20 : baseWeakCost
        }
        if turkishVowels.contains(droppedChar) {
            return isInitial ? 0.65 : baseWeakCost + 0.06
        }
        // Güçlü ünsüz (k, p, t, b, d, g, m, s, ş vb.) yutulduysa orta-yüksek ceza
        return isInitial ? 0.85 : 0.68
    }

    private static func substitutionCost(
        spoken s: Character,
        target t: Character,
        profile: SpeechToleranceProfile,
        speakerProfile: ActiveSpeakerArticulationProfile,
        tuning: SpeechToleranceTuning = .balanced
    ) -> Double {
        if s == t { return 0.0 }

        // 1. Türkçe noktalı/noktasız ünlü çiftleri (ö/o, ü/u, ı/i)
        if (s == "ö" && t == "o") || (s == "o" && t == "ö") ||
           (s == "ü" && t == "u") || (s == "u" && t == "ü") ||
           (s == "ı" && t == "i") || (s == "i" && t == "ı") {
            return 0.15
        }

        // 2. Yakın ünlüler (hızlı okumada daralma: e/i, a/e, o/u, a/ı)
        if turkishVowels.contains(s) && turkishVowels.contains(t) {
            if (s == "e" && t == "i") || (s == "i" && t == "e") ||
               (s == "a" && t == "e") || (s == "e" && t == "a") ||
               (s == "o" && t == "u") || (s == "u" && t == "o") ||
               (s == "ö" && t == "ü") || (s == "ü" && t == "ö") ||
               (s == "a" && t == "ı") || (s == "ı" && t == "a") {
                return 0.28
            }
            return 0.45
        }

        // 3. Klasik Türkçe ötümlü/ötümsüz akustik çiftler (p-b, t-d, k-g, m-n vb.)
        let acousticPairs: [(Character, Character)] = [
            ("p", "b"), ("t", "d"), ("k", "g"), ("ç", "c"),
            ("ş", "s"), ("z", "s"), ("f", "v"), ("m", "n"), ("j", "ş"), ("j", "c")
        ]
        for (a, b) in acousticPairs {
            if (s == a && t == b) || (s == b && t == a) {
                var cost = 0.24
                if speakerProfile.hasLetterConfusion && (a == "p" || a == "m" || a == "t") {
                    cost -= 0.04
                }
                return cost
            }
        }

        // 3.5 Görsel / Ayna Harf Karıştırma Çiftleri (disleksi & hızlı okuma: b-d, p-d, p-q, b-q, p-g, u-n)
        if tuning.letterConfusionEnabled {
            let mirrorPairs: [(Character, Character)] = [
                ("b", "d"), ("p", "d"), ("p", "q"), ("b", "q"), ("p", "g"), ("u", "n")
            ]
            for (a, b) in mirrorPairs {
                if (s == a && t == b) || (s == b && t == a) {
                    var cost = (profile == .maximum) ? 0.20 : 0.25
                    if speakerProfile.hasLetterConfusion { cost -= 0.05 }
                    return cost
                }
            }
        }

        guard tuning.mispronunciationEnabled else { return 1.0 }

        // 4. Peltek R (Rhotacism): r <-> y, l, v, w, ğ
        let rhotacismSet: Set<Character> = ["y", "l", "v", "w", "ğ"]
        if (t == "r" && rhotacismSet.contains(s)) || (s == "r" && rhotacismSet.contains(t)) {
            var cost = (profile == .maximum) ? 0.24 : 0.28
            if speakerProfile.hasRhotacism { cost -= 0.06 }
            return cost
        }

        // 5. Peltek S/Ş/Z (Interdental Sigmatism): s/ş/z <-> t/d/f
        let sibilants: Set<Character> = ["s", "ş", "z"]
        let interdentals: Set<Character> = ["t", "d", "f"]
        if (sibilants.contains(t) && interdentals.contains(s)) ||
           (sibilants.contains(s) && interdentals.contains(t)) {
            var cost = (profile == .maximum) ? 0.25 : 0.30
            if speakerProfile.hasSigmatism { cost -= 0.06 }
            return cost
        }

        // 6. Peltek C/Ç: c/ç <-> t/d/s/ş/z
        let affricates: Set<Character> = ["c", "ç"]
        let affricateSubs: Set<Character> = ["t", "d", "s", "ş", "z"]
        if (affricates.contains(t) && affricateSubs.contains(s)) ||
           (affricates.contains(s) && affricateSubs.contains(t)) {
            var cost = (profile == .maximum) ? 0.28 : 0.32
            if speakerProfile.hasSigmatism { cost -= 0.05 }
            return cost
        }

        // 7. Peltek L (Lambdacism): l <-> y, v
        if (t == "l" && (s == "y" || s == "v")) || (s == "l" && (t == "y" || t == "v")) {
            return (profile == .maximum) ? 0.28 : 0.32
        }

        // 8. Damaksıl öne kayma (Velar fronting): k/g <-> t/d
        if ((t == "k" || t == "g") && (s == "t" || s == "d")) ||
           ((s == "k" || s == "g") && (t == "t" || t == "d")) {
            return 0.40
        }

        return 1.0
    }

    /// Uzun kelimelerde (7+ harf) konuşmacı birkaç harf/hece yuttuğunda sıralı ünsüz iskeletinin
    /// hedef kelimenin artikülatör iskeleti içinde korunup korunmadığını ölçer.
    private static func elidedConsonantSkeletonScore(spoken: String, target: String) -> Double {
        let sCons = articulatoryConsonantClasses(spoken)
        let tCons = articulatoryConsonantClasses(target)
        guard sCons.count >= 3, tCons.count >= 4, sCons.count <= tCons.count else { return 0.0 }

        // İlk harf sınıfı uyumu (veya hedef "h" ile başlayıp yutulduysa ikinci harf)
        let firstMatches: Bool = {
            guard let sf = spoken.first, let tf = target.first else { return false }
            if articulatoryClass(sf) == articulatoryClass(tf) { return true }
            if tf == "h", let tSecond = target.dropFirst().first {
                return articulatoryClass(sf) == articulatoryClass(tSecond)
            }
            return false
        }()
        guard firstMatches else { return 0.0 }

        // sCons, tCons içinde sıralı alt dizi (subsequence) mi?
        var ti = 0
        var matched = 0
        for sc in sCons {
            while ti < tCons.count && tCons[ti] != sc {
                ti += 1
            }
            if ti < tCons.count {
                matched += 1
                ti += 1
            } else {
                break
            }
        }

        guard matched == sCons.count else { return 0.0 }
        let coverage = Double(matched) / Double(tCons.count)
        guard coverage >= 0.65 else { return 0.0 }
        return min(0.88, 0.74 + (coverage * 0.16))
    }

    private static func articulatoryConsonantClasses(_ word: String) -> [Character] {
        var classes: [Character] = []
        classes.reserveCapacity(word.count)
        var last: Character?
        for ch in word {
            if turkishVowels.contains(ch) || ch == "ğ" || ch == "h" { continue }
            let cls = articulatoryClass(ch)
            if cls != last {
                classes.append(cls)
                last = cls
            }
        }
        return classes
    }

    private static func articulatoryClass(_ ch: Character) -> Character {
        switch ch {
        case "p", "b": return "B"
        case "f", "v": return "V"
        case "k", "g": return "K"
        case "m", "n": return "M"
        case "r", "l", "y", "w": return "R"
        case "s", "ş", "z", "t", "d", "c", "ç", "j": return "S"
        default: return ch
        }
    }
}
