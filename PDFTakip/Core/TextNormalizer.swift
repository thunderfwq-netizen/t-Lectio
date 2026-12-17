import Foundation

enum TextNormalizer {
    private static let turkishLocale = Locale(identifier: "tr_TR")

    static let shortStopWords: Set<String> = [
        "ve", "bir", "da", "de", "bu", "ki", "ile", "mi", "mı", "mu", "mü",
        "ya", "ne", "o", "şu", "için", "gibi", "daha", "en", "çok", "ama",
        "the", "a", "an", "in", "on", "of", "to", "is", "it", "and", "or"
    ]

    /// Satır sonu tire ile bölünmüş kelimeleri birleştirir (örn: "geliş-" + "tirme" -> "geliştirme").
    private static let hyphenRegex = try? NSRegularExpression(
        pattern: #"([\p{L}])-\s*[\r\n]+\s*([\p{L}])"#,
        options: []
    )

    static func rejoinHyphenatedLines(_ text: String) -> String {
        guard let regex = hyphenRegex else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "$1$2")
    }

    private static let alnumScalars = CharacterSet.letters.union(.decimalDigits)
    private static let whitespaceAndSeparatorScalars = CharacterSet.whitespacesAndNewlines.union(
        CharacterSet(charactersIn: "—–-/()[]{}«»\"“”„…;:,.!?•·|\\")
    )

    /// Türkçe karakter kurallarına uygun küçük harfe çevirir, NFKC ligatürlerini (ﬁ/ﬂ/ﬃ) açar,
    /// Türkçe şapkalı ünlüleri (â/î/û -> a/i/u) sadeleştirir ve noktalamayı temizler.
    static func normalizeWord(_ raw: String, localeIdentifier: String = "tr_TR") -> String {
        let isTurkish = localeIdentifier.hasPrefix("tr") || localeIdentifier.hasPrefix("TR")
        let locale = isTurkish ? turkishLocale : Locale(identifier: localeIdentifier)
        let needsNFKC = raw.unicodeScalars.contains(where: { $0.value > 0x017F })
        let base = needsNFKC ? raw.precomposedStringWithCompatibilityMapping : raw
        let lowered = base.lowercased(with: locale)
        var cleaned = String.UnicodeScalarView()
        cleaned.reserveCapacity(lowered.unicodeScalars.count)
        for scalar in lowered.unicodeScalars where alnumScalars.contains(scalar) {
            if isTurkish {
                switch scalar.value {
                case 0x00E2: cleaned.append("a") // â -> a
                case 0x00EE: cleaned.append("i") // î -> i
                case 0x00FB: cleaned.append("u") // û -> u
                default: cleaned.append(scalar)
                }
            } else {
                cleaned.append(scalar)
            }
        }
        return String(cleaned)
    }

    /// Tireli veya noktalama ile bitişik yazılmış ifadeler için hem bitişik hem parçalı eşleşme adayları üretir.
    static func compoundAlternatives(for raw: String, localeIdentifier: String = "tr_TR") -> [String] {
        var candidates: [String] = []
        let whole = normalizeWord(raw, localeIdentifier: localeIdentifier)
        if !whole.isEmpty { candidates.append(whole) }
        let parts = tokenizeTranscript(raw, localeIdentifier: localeIdentifier)
        if parts.count > 1 {
            for part in parts where !candidates.contains(part) {
                candidates.append(part)
            }
        }
        return candidates
    }

    /// Sayısal PDF token'larını (örn. "1071", "1923") Türkçe veya İngilizce konuşma kelimelerine genişletir.
    static func expandNumberToWords(_ token: String, localeIdentifier: String = "tr_TR") -> [String] {
        let digitsOnly = token.unicodeScalars.filter { CharacterSet.decimalDigits.contains($0) }
        guard !digitsOnly.isEmpty, digitsOnly.count == token.unicodeScalars.count,
              let value = Int(token), value >= 0, value <= 999_999 else {
            return []
        }
        let isTurkish = localeIdentifier.lowercased().hasPrefix("tr")
        return isTurkish ? turkishNumberWords(value) : englishNumberWords(value)
    }

    private static func turkishNumberWords(_ n: Int) -> [String] {
        if n == 0 { return ["sıfır"] }
        let ones = ["", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz"]
        let tens = ["", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan"]
        var words: [String] = []
        let thousands = n / 1000
        let remainder = n % 1000
        if thousands > 0 {
            if thousands > 1 { words.append(contentsOf: turkishUnderThousand(thousands, ones: ones, tens: tens)) }
            words.append("bin")
        }
        if remainder > 0 {
            words.append(contentsOf: turkishUnderThousand(remainder, ones: ones, tens: tens))
        }
        return words
    }

    private static func turkishUnderThousand(_ n: Int, ones: [String], tens: [String]) -> [String] {
        var out: [String] = []
        let h = n / 100
        let t = (n % 100) / 10
        let o = n % 10
        if h > 0 {
            if h > 1 { out.append(ones[h]) }
            out.append("yüz")
        }
        if t > 0 { out.append(tens[t]) }
        if o > 0 { out.append(ones[o]) }
        return out
    }

    private static func englishNumberWords(_ n: Int) -> [String] {
        if n == 0 { return ["zero"] }
        let ones = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
                    "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
        let tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
        func under1000(_ v: Int) -> [String] {
            var res: [String] = []
            if v >= 100 { res.append(ones[v / 100]); res.append("hundred") }
            let r = v % 100
            if r >= 20 {
                res.append(tens[r / 10])
                if r % 10 > 0 { res.append(ones[r % 10]) }
            } else if r > 0 {
                res.append(ones[r])
            }
            return res
        }
        var out: [String] = []
        if n >= 1000 { out.append(contentsOf: under1000(n / 1000)); out.append("thousand") }
        if n % 1000 > 0 { out.append(contentsOf: under1000(n % 1000)) }
        return out
    }

    /// Bir metin dizisini boşluk ve ayırıcı noktalama sınırlarına (örn. em dash '—') göre normalize edilmiş kelimelere böler.
    /// Türkçe kesme işareti (' / ’) kelime içi apostrof olarak korunur (örn. "İstanbul'da" -> "istanbulda").
    static func tokenizeTranscript(_ text: String, localeIdentifier: String = "tr_TR") -> [String] {
        var result: [String] = []
        var currentToken = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if whitespaceAndSeparatorScalars.contains(scalar) {
                if !currentToken.isEmpty {
                    let normalized = normalizeWord(String(currentToken), localeIdentifier: localeIdentifier)
                    if !normalized.isEmpty { result.append(normalized) }
                    currentToken.removeAll(keepingCapacity: true)
                }
            } else {
                currentToken.append(scalar)
            }
        }
        if !currentToken.isEmpty {
            let normalized = normalizeWord(String(currentToken), localeIdentifier: localeIdentifier)
            if !normalized.isEmpty { result.append(normalized) }
        }
        return result
    }

    /// Normalize edilmiş Levenshtein benzerlik oranı [0.0, 1.0].
    static func similarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1.0 }
        if a.isEmpty || b.isEmpty { return 0.0 }

        // O10: Farklı yıllar/sayılar (örn. 1990 vs 1991) yüksek toleransta bile yanlış eşleşmesin
        let aDigits = a.allSatisfy { $0.isNumber }
        let bDigits = b.allSatisfy { $0.isNumber }
        if aDigits && bDigits {
            return 0.0
        }

        // O10: Türkçe yumuşak-g (ğ) düşmesi telaffuzunda (örn. "ağaç" ~ "aaç") yüksek benzerlik
        if (a.contains("ğ") || b.contains("ğ")),
           a.replacingOccurrences(of: "ğ", with: "") == b.replacingOccurrences(of: "ğ", with: "") {
            return 0.92
        }

        let aChars = Array(a)
        let bChars = Array(b)
        let m = aChars.count
        let n = bChars.count

        // Türkçe ek ve kısmi telaffuz toleransı için güçlü ortak ön ek kontrolü
        let minLen = min(m, n)
        let maxLen = max(m, n)
        if minLen >= 4 {
            var commonPrefix = 0
            while commonPrefix < minLen && aChars[commonPrefix] == bChars[commonPrefix] {
                commonPrefix += 1
            }
            if commonPrefix >= 4 {
                let prefixRatio = Double(commonPrefix) / Double(maxLen)
                if prefixRatio >= 0.72 {
                    return max(0.80, prefixRatio)
                }
                // Türkçe çekim eki farklılıklarında (örn: "kitaplarından" vs "kitapları") kök eşleşmesi
                // (turkishStem en az 4 harfli ön eki koruduğu için commonPrefix < 4 iken eşitlik matematiksel olarak imkansızdır)
                let stemA = turkishStem(a)
                let stemB = turkishStem(b)
                if stemA.count >= 4 && stemA == stemB {
                    return 0.88
                }
            }
        }

        // Hızlı Levenshtein mesafesi (tek satır ContiguousArray tamponlu)
        var prev = ContiguousArray(0...n)
        var curr = ContiguousArray(repeating: 0, count: n + 1)

        for i in 1...m {
            curr[0] = i
            for j in 1...n {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                curr[j] = min(
                    prev[j] + 1,
                    curr[j - 1] + 1,
                    prev[j - 1] + cost
                )
            }
            swap(&prev, &curr)
        }

        let distance = prev[n]
        return max(0.0, 1.0 - (Double(distance) / Double(maxLen)))
    }

    /// Uzun Türkçe kelimelerden sık kullanılan çekim eklerini kırpar (en az 4 harfli kök korur).
    private static let turkishSuffixes: [String] = [
        "larından", "lerinden", "larındaki", "lerindeki",
        "larını", "lerini", "larına", "lerine", "larında", "lerinde",
        "ları", "leri",
        "daki", "deki", "taki", "teki",
        "ndan", "nden", "dan", "den", "tan", "ten",
        "lar", "ler", "nın", "nin", "nun", "nün",
        "yla", "yle", "lık", "lik", "luk", "lük",
        "sız", "siz", "suz", "süz", "dır", "dir", "dur", "dür", "tır", "tir", "tur", "tür"
    ]

    static func turkishStem(_ word: String) -> String {
        var s = word
        var charCount = s.count
        guard charCount >= 7 else { return s }
        for _ in 0..<2 {
            var stripped = false
            for suf in turkishSuffixes {
                let sufLen = suf.count
                if (charCount - sufLen) >= 4 && s.hasSuffix(suf) {
                    s = String(s.dropLast(sufLen))
                    charCount -= sufLen
                    stripped = true
                    break
                }
            }
            if !stripped || charCount < 7 { break }
        }
        return s
    }

    /// Türkçe telaffuzda sık karıştırılan harfleri (p/b, t/d, k/g, ç/c, ş/s, ö/o, ü/u, ı/i, ğ)
    /// ortak fonetik iskelete indirger ve tekrarlı harfleri (örn: "ss" -> "s") sadeleştirir.
    static func phoneticSkeleton(_ word: String) -> String {
        var result = ""
        result.reserveCapacity(word.count)
        var lastChar: Character?
        for ch in word {
            let mapped: Character?
            switch ch {
            case "ö": mapped = "o"
            case "ü": mapped = "u"
            case "ı": mapped = "i"
            case "ş": mapped = "s"
            case "ç": mapped = "c"
            case "p": mapped = "b"
            case "t": mapped = "d"
            case "k": mapped = "g"
            case "f": mapped = "v"
            case "z": mapped = "s"
            case "ğ": mapped = nil
            default: mapped = ch
            }
            if let m = mapped, m != lastChar {
                result.append(m)
                lastChar = m
            }
        }
        return result
    }

    /// Yanlış/kekelenerek okunan Türkçe kelimelerde fonetik iskelet benzerliği [0.0, 1.0].
    static func phoneticSimilarity(_ a: String, _ b: String) -> Double {
        let pa = phoneticSkeleton(a)
        let pb = phoneticSkeleton(b)
        guard pa.count >= 3, pb.count >= 3 else { return 0.0 }
        return similarity(pa, pb)
    }

    /// Deepgram Nova-3 Keyterm Prompting kılavuzuna göre genel/sık kullanılan kelimeler
    /// keyterm bütçesini tüketmemesi için hariç tutulur.
    static let genericKeytermStopWords: Set<String> = [
        "olarak", "kadar", "sonra", "önce", "içinde", "ancak", "fakat", "bütün", "zaman",
        "şekilde", "birlikte", "arasında", "üzerinde", "hakkında", "dolayı", "böyle", "şöyle",
        "diğer", "büyük", "küçük", "yeni", "eski", "kendi", "şimdi", "burada", "orada",
        "çünkü", "eğer", "hatta", "yalnız", "sadece", "göre", "karşı", "doğru", "bunun",
        "onun", "onlar", "bunlar", "bizim", "sizin", "olan", "oldu", "olur", "olmuş",
        "vardır", "yoktur", "değil", "etmek", "yapmak", "olmak", "geldi", "gitti",
        "about", "after", "before", "between", "could", "would", "should", "their",
        "there", "these", "those", "through", "under", "where", "which", "while", "other"
    ]

    private static let keytermTrimSet = CharacterSet.punctuationCharacters
        .union(.whitespacesAndNewlines)
        .union(.symbols)

    /// Yaklaşan pencereden Deepgram Nova-3 Keyterm Prompting kurallarına uygun
    /// (noktalamasız, çok kelimeli özel isim öbekli, genel kelimelerden arındırılmış) terimleri çıkarır.
    static func extractUpcomingKeyterms(
        from tokens: [WordToken],
        startIndex: Int,
        scanLength: Int = 180,
        limit: Int = 45
    ) -> [String] {
        guard !tokens.isEmpty, startIndex < tokens.count else { return [] }
        let start = max(0, startIndex)
        let scanEnd = min(tokens.count, start + max(scanLength, limit * 3))
        guard start < scanEnd else { return [] }

        var scored: [(term: String, score: Int, order: Int)] = []
        var idx = start
        while idx < scanEnd {
            let token = tokens[idx]
            let cleaned = token.rawText.trimmingCharacters(in: keytermTrimSet)
            let norm = token.normalizedText

            let isAfterSentenceEnd: Bool = {
                guard idx > 0 else { return true }
                let prev = tokens[idx - 1].rawText
                return prev.hasSuffix(".") || prev.hasSuffix("!") || prev.hasSuffix("?") || prev.hasSuffix(":")
            }()

            // Çok kelimeli özel isim öbeği tespiti (örn: "Ahmet Hamdi Tanpınar", "Yahya Kemal")
            if let first = cleaned.first, first.isUppercase,
               norm.count >= 3, !shortStopWords.contains(norm),
               cleaned.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" }) {
                var phraseParts: [String] = [cleaned]
                var nextIdx = idx + 1
                while nextIdx < scanEnd && phraseParts.count < 3 {
                    let prevRaw = tokens[nextIdx - 1].rawText
                    if prevRaw.hasSuffix(",") || prevRaw.hasSuffix(".") || prevRaw.hasSuffix(";") || prevRaw.hasSuffix(":") {
                        break
                    }
                    let nextClean = tokens[nextIdx].rawText.trimmingCharacters(in: keytermTrimSet)
                    let nextNorm = tokens[nextIdx].normalizedText
                    guard let nf = nextClean.first, nf.isUppercase,
                          nextNorm.count >= 3,
                          !shortStopWords.contains(nextNorm),
                          nextClean.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" }) else {
                        break
                    }
                    phraseParts.append(nextClean)
                    nextIdx += 1
                }
                if phraseParts.count >= 2 {
                    let phrase = phraseParts.joined(separator: " ")
                    scored.append((phrase, 12, idx))
                    // Soyad / son özel isim de tekil olarak eklenir
                    if let lastPart = phraseParts.last, lastPart.count >= 4 {
                        scored.append((lastPart, 9, idx))
                    }
                    idx = nextIdx
                    continue
                } else if !isAfterSentenceEnd && !genericKeytermStopWords.contains(norm) {
                    scored.append((cleaned, 8, idx))
                    idx += 1
                    continue
                }
            }

            // Genel olmayan nadir/uzun veya kesmeli/tireli alan terimleri (Deepgram kılavuzu: küçük harf)
            if norm.count >= 6,
               !shortStopWords.contains(norm),
               !genericKeytermStopWords.contains(norm),
               cleaned.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" }) {
                let formatted = cleaned.lowercased(with: turkishLocale)
                let bonus = (cleaned.contains("'") || cleaned.contains("’") || cleaned.contains("-") || norm.count >= 9) ? 5 : 3
                scored.append((formatted, bonus, idx))
            }
            idx += 1
        }

        // En yüksek puanlıları öne al, yakınlık sırasını koru ve tekilleştir
        let ranked = scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.order < rhs.order
        }
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(limit)
        for item in ranked {
            let dedupKey = item.term.lowercased(with: turkishLocale)
            if seen.insert(dedupKey).inserted {
                result.append(item.term)
                if result.count >= limit { break }
            }
        }
        return result
    }

    /// PDF içindeki karakter adları (cümle içi büyük harfli özel isimler) ve uzun/nadir edebiyat terimlerini çıkarır.
    /// Deepgram Nova-3 `keyterm` parametresi için en değerli en fazla `limit` kelimeyi döndürür.
    static func extractKeyterms(from tokens: [WordToken], limit: Int = 45) -> [String] {
        guard !tokens.isEmpty else { return [] }

        var scores: [String: Int] = [:]
        var displayForm: [String: String] = [:]
        var frequencies: [String: Int] = [:]

        for idx in 0..<tokens.count {
            let raw = tokens[idx].rawText.trimmingCharacters(in: .punctuationCharacters)
            let norm = tokens[idx].normalizedText
            guard norm.count >= 4, !shortStopWords.contains(norm), !genericKeytermStopWords.contains(norm) else { continue }
            guard raw.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" }) else { continue }

            frequencies[norm, default: 0] += 1
            if displayForm[norm] == nil {
                displayForm[norm] = raw
            }

            // Cümle başı değilse ve büyük harfle başlıyorsa yüksek olasılıkla özel isimdir (karakter/yer adı)
            let isAfterSentenceEnd: Bool = {
                guard idx > 0 else { return true }
                let prev = tokens[idx - 1].rawText
                return prev.hasSuffix(".") || prev.hasSuffix("!") || prev.hasSuffix("?") || prev.hasSuffix(":")
            }()

            if let firstChar = raw.first, firstChar.isUppercase, !isAfterSentenceEnd {
                scores[norm, default: 0] += 6
                displayForm[norm] = raw
            } else if norm.count >= 8 {
                scores[norm, default: 0] += 2
            }
        }

        // Çok sık geçen sıradan kelimeleri ele, özel isim ve nadir edebiyat kelimelerini öne al
        let ranked = scores.compactMap { norm, baseScore -> (String, Int)? in
            guard let term = displayForm[norm] else { return nil }
            let freq = frequencies[norm] ?? 1
            let bonus = (freq >= 2 && freq <= 25) ? 4 : 0
            return (term, baseScore + bonus)
        }
        .sorted { $0.1 > $1.1 }

        var unique: [String] = []
        var seen = Set<String>()
        for (term, _) in ranked {
            let key = term.lowercased()
            if seen.insert(key).inserted {
                unique.append(term)
                if unique.count >= limit { break }
            }
        }
        return unique
    }
}
