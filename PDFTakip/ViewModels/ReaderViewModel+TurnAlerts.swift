import Foundation
import UIKit
import AudioToolbox
import UserNotifications

/// Sıra uyarısı (isim/tetik kelime), çoklu sağlayıcı akıllı çağrı denetimi, bildirim/titreşim ve geçici durum çubuğu.
extension ReaderViewModel {
    // MARK: - Anlık Göz Kilidi & İsim/Tetik Kelime Uyarısı
    func triggerReturnSpotlight() {
        guard extractedDoc != nil else { return }
        uiSyncedWordIndex = currentWordIndex
        spotlightFlashToken += 1
        if settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    /// `foldTurkishDiacritics` uygulanmış (ASCII-katlanmış) Türkçe hitap ve çekim ekleri.
    private static let turkishVocativeSuffixes: Set<String> = [
        "cigim", "cugum", "cim", "cum", "acim", "ecim", "cagiz", "cegiz",
        "im", "um", "ya", "ye", "yi", "yu",
        "dan", "den", "tan", "ten", "in", "un",
        "da", "de", "ta", "te", "na", "ne", "ni", "nu",
        "la", "le", "lar", "ler", "sin", "sun",
        "ca", "ce", "ci", "cu",
        "a", "e", "i", "u", "m", "n"
    ]

    /// 3 harfli isimlerde ipucu kelimesi olmadan da sıfır yanlış-alarm güvenliğiyle kabul edilen kesin hitap ekleri.
    private static let unambiguousShortVocativeSuffixes: Set<String> = [
        "cim", "cum", "cigim", "cugum"
    ]

    /// Ünsüz yumuşaması yalnızca ünlü ile başlayan eklerde gerçekleşir (örn. "burağa", "tarığın", "merice").
    private static let turkishVowelSuffixes: Set<String> = [
        "a", "e", "i", "u", "im", "in", "um", "un"
    ]

    /// Deepgram Nova-3 özel isim keyterm önerisi için Türkçe uyumlu büyük baş harf (örn. "ilker" -> "İlker").
    static func turkishTitleCase(_ word: String, locale: Locale = Locale(identifier: "tr_TR")) -> String {
        guard let first = word.first else { return word }
        let head = String(first).uppercased(with: locale)
        let tail = String(word.dropFirst()).lowercased(with: locale)
        return head + tail
    }

    /// Optimal String Alignment (Damerau-Levenshtein) benzerliği: bitişik harf yer değişimini (örn. "ahmet" <-> "amhet") 1 hata sayar.
    static func damerauSimilarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1.0 }
        let aChars = Array(a)
        let bChars = Array(b)
        let m = aChars.count
        let n = bChars.count
        guard m > 0, n > 0 else { return 0.0 }
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in 0...m { dp[i][0] = i }
        for j in 0...n { dp[0][j] = j }
        for i in 1...m {
            for j in 1...n {
                let cost = (aChars[i - 1] == bChars[j - 1]) ? 0 : 1
                var best = min(dp[i - 1][j] + 1, dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost)
                if i > 1, j > 1, aChars[i - 1] == bChars[j - 2], aChars[i - 2] == bChars[j - 1] {
                    best = min(best, dp[i - 2][j - 2] + 1)
                }
                dp[i][j] = best
            }
        }
        return max(0.0, 1.0 - (Double(dp[m][n]) / Double(max(m, n))))
    }

    private static func foldTurkishDiacritics(_ text: String) -> String {
        var result = String()
        result.reserveCapacity(text.count)
        for ch in text {
            switch ch {
            case "ç", "Ç": result.append("c")
            case "ğ", "Ğ": result.append("g")
            case "ı", "I", "İ": result.append("i")
            case "ö", "Ö": result.append("o")
            case "ş", "Ş": result.append("s")
            case "ü", "Ü": result.append("u")
            default: result.append(ch)
            }
        }
        return result
    }

    /// Türkçe ünsüz yumuşaması köklerini üretir (örn. "burak" -> "burag", "tarık" -> "tarig", "meriç" -> "meric", "murat" -> "murad").
    private static func softenedTurkishStem(raw rawWord: String, folded foldedWord: String) -> String? {
        guard foldedWord.count >= 4, let lastFolded = foldedWord.last else { return nil }
        let stem = String(foldedWord.dropLast())
        if rawWord.last == "ç" || rawWord.last == "Ç" {
            return stem + "c"
        }
        switch lastFolded {
        case "k": return stem + "g"
        case "p": return stem + "b"
        case "t": return stem + "d"
        default: return nil
        }
    }

    private static func matchesSingleTriggerWord(
        spoken rawSpoken: String,
        keyword rawKeyword: String,
        allowShortVocativeSuffix: Bool = false
    ) -> Bool {
        if rawSpoken == rawKeyword { return true }
        let spoken = foldTurkishDiacritics(rawSpoken)
        let kw = foldTurkishDiacritics(rawKeyword)
        if spoken == kw { return true }

        // Türkçe hitap/çekim ekleri (örn. "ahmet" <-> "ahmetcim", "ömer" <-> "omere", "efe" <-> "efeye")
        // 3 harfli isimlerde kesin hitap ekleri ("-cim/-cım/-cum/-cüm") her zaman; kısa ekler yalnızca çağrı ipucuyla geçer.
        if spoken.hasPrefix(kw) {
            let suffix = String(spoken.dropFirst(kw.count))
            if kw.count >= 4 && turkishVocativeSuffixes.contains(suffix) {
                return true
            }
            if kw.count == 3 {
                if unambiguousShortVocativeSuffixes.contains(suffix) {
                    return true
                }
                if allowShortVocativeSuffix && turkishVocativeSuffixes.contains(suffix) {
                    return true
                }
            }
        }

        // Türkçe ünsüz yumuşaması (yalnızca ünlü eklerle: "burak" <-> "burağa", "meriç" <-> "merice", "murat" <-> "murada")
        if let softStem = softenedTurkishStem(raw: rawKeyword, folded: kw), spoken.hasPrefix(softStem) {
            let suffix = String(spoken.dropFirst(softStem.count))
            if turkishVowelSuffixes.contains(suffix) {
                return true
            }
        }

        // STT'nin yumuşak 'ğ' harfini tamamen düşürdüğü durumlar (örn. "burağa" -> "buraa", "tarığı" -> "tarii")
        // "burada"/"buraya" gibi yaygın kelimelerde yanlış tetiği önlemek için yalnızca çift ünlü eşleşmesine izin verir.
        if kw.count >= 4, kw.last == "k" {
            let bareStem = String(kw.dropLast())
            if let stemVowel = bareStem.last,
               "aeiou".contains(stemVowel),
               spoken.hasPrefix(bareStem) {
                let suffix = String(spoken.dropFirst(bareStem.count))
                if suffix == String(stemVowel) {
                    return true
                }
            }
        }

        // Yakın STT harf hatası, harf yer değişimi (Damerau), amfi yankısı veya peltek telaffuz toleransı
        if kw.count >= 5 {
            if TextNormalizer.similarity(spoken, kw) >= 0.78 || damerauSimilarity(spoken, kw) >= 0.78 {
                return true
            }
            // Ek almış 5+ harfli isimde kök bazlı Damerau kontrolü (örn. "amete" -> "amet" <-> "ahmet" = 0.80)
            for suf in turkishVowelSuffixes where spoken.hasSuffix(suf) {
                let stripped = String(spoken.dropLast(suf.count))
                if stripped.count >= 4 && damerauSimilarity(stripped, kw) >= 0.78 {
                    return true
                }
            }
            if SpeechArticulationEngine.similarity(spoken: rawSpoken, target: rawKeyword, profile: .articulatory) >= 0.80 {
                return true
            }
            if TextNormalizer.phoneticSimilarity(spoken, kw) >= 0.78 {
                return true
            }
        } else if kw.count == 4 && spoken.count >= 4 && spoken.first == kw.first {
            // 4 harfli isimlerde 1 harf STT hatasını yakala (örn. "mert" <-> "merk", "kaan" <-> "kaen")
            if TextNormalizer.similarity(spoken, kw) >= 0.75 {
                return true
            }
            if SpeechArticulationEngine.similarity(spoken: rawSpoken, target: rawKeyword, profile: .articulatory) >= 0.80 {
                return true
            }
        }
        return false
    }

    /// Deepgram'ın kısa 1-3 kelimelik parçaları boyunca çok kelimeli tetikleri ve bölünmüş isimleri
    /// yakalayabilmek için son 6-10 saniyenin normalize kelimelerini kayan pencerede biriktirir.
    func appendToTriggerRollingBuffer(transcript: String, now: Date) -> String {
        let newTokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: settings.speechLanguage.rawValue)
        guard !newTokens.isEmpty else { return transcript }

        let isLargeHall = isAmphitheaterModeEnabled || (settings.classroomModeEnabled && settings.classroomSensitivity == .ultraDistant)
        let bufferTimeout: TimeInterval = isLargeHall ? 10.0 : 6.0
        let maxBufferWords = isLargeHall ? 36 : 24
        if now.timeIntervalSince(recentTriggerBufferUpdatedAt) > bufferTimeout {
            recentTriggerWords.removeAll(keepingCapacity: true)
        }
        recentTriggerBufferUpdatedAt = now

        // Kısmi transkript (interim) yenilemelerinde aynı kuyruğu üst üste ekleme
        let maxOverlap = min(recentTriggerWords.count, newTokens.count)
        var overlap = 0
        if maxOverlap > 0 {
            for len in stride(from: maxOverlap, through: 1, by: -1) {
                let tailSlice = recentTriggerWords.suffix(len)
                let headSlice = newTokens.prefix(len)
                if tailSlice.elementsEqual(headSlice) {
                    overlap = len
                    break
                }
            }
        }

        if overlap < newTokens.count {
            recentTriggerWords.append(contentsOf: newTokens.dropFirst(overlap))
            if recentTriggerWords.count > maxBufferWords {
                recentTriggerWords.removeFirst(recentTriggerWords.count - maxBufferWords)
            }
        }
        return recentTriggerWords.joined(separator: " ")
    }

    func resetTriggerRollingBuffer() {
        recentTriggerWords.removeAll(keepingCapacity: true)
        recentTriggerBufferUpdatedAt = .distantPast
        lastGeminiCheckedTranscriptTail = ""
        inFlightTurnAITask?.cancel()
        inFlightTurnAITask = nil
        turnCheckEpoch &+= 1
    }

    /// Transkriptte kullanıcının eklediği bir veya birden fazla isim/tetik kelimesini
    /// Türkçe hitap ekleri, ünsüz yumuşaması, diyakritik düşmesi, bölünmüş isimler ve çok kelimeli ifadelerle yakalar.
    static func findTriggeredKeyword(
        in transcript: String,
        keywords: [String],
        localeIdentifier: String,
        maxWindowWords: Int = 36
    ) -> String? {
        guard !keywords.isEmpty else { return nil }
        let locale = Locale(identifier: localeIdentifier)
        let recentTokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        guard !recentTokens.isEmpty else { return nil }
        let tailWords = Array(recentTokens.suffix(max(24, maxWindowWords)))
        let tailPhrase = tailWords.joined(separator: " ")
        let foldedTailPhrase = foldTurkishDiacritics(tailPhrase)
        let hasCue = containsClassroomCalloutCue(in: tailPhrase, localeIdentifier: localeIdentifier)

        for keyword in keywords {
            let kwTokens = TextNormalizer.tokenizeTranscript(keyword, localeIdentifier: localeIdentifier)
            guard !kwTokens.isEmpty else { continue }

            if kwTokens.count >= 2 {
                let normPhrase = kwTokens.joined(separator: " ")
                let foldedPhrase = foldTurkishDiacritics(normPhrase)
                if tailPhrase.contains(normPhrase) || foldedTailPhrase.contains(foldedPhrase) {
                    return keyword
                }
                // Bitişik yazılmış iki kelimeli tetik (örn. "sıra sende" <-> "sırasende")
                let joinedKw = kwTokens.joined()
                if tailWords.contains(where: { matchesSingleTriggerWord(spoken: $0, keyword: joinedKw, allowShortVocativeSuffix: hasCue) }) {
                    return keyword
                }
                // Çok kelimeli ifadelerde bulanık pencere eşleşmesi (örn. "devam et" <-> "devam edelim")
                if tailWords.count >= kwTokens.count {
                    for start in 0...(tailWords.count - kwTokens.count) {
                        var allMatched = true
                        for offset in 0..<kwTokens.count {
                            let spoken = tailWords[start + offset]
                            let target = kwTokens[offset]
                            let ok = matchesSingleTriggerWord(spoken: spoken, keyword: target, allowShortVocativeSuffix: hasCue)
                                || (target.count >= 2 && foldTurkishDiacritics(spoken).hasPrefix(foldTurkishDiacritics(target)) && spoken.count <= target.count + 5)
                            if !ok {
                                allMatched = false
                                break
                            }
                        }
                        if allMatched {
                            return keyword
                        }
                    }
                }
            } else {
                let lowerKw = kwTokens[0].lowercased(with: locale)
                for idx in 0..<tailWords.count {
                    if matchesSingleTriggerWord(spoken: tailWords[idx], keyword: lowerKw, allowShortVocativeSuffix: hasCue) {
                        return keyword
                    }
                    // Deepgram bir ismi ikiye böldüyse (örn. "gök tuğ" <-> "göktuğ", "berk ay" <-> "berkay")
                    if lowerKw.count >= 5 && idx + 1 < tailWords.count {
                        let merged = tailWords[idx] + tailWords[idx + 1]
                        if merged.count <= lowerKw.count + 4 && matchesSingleTriggerWord(spoken: merged, keyword: lowerKw, allowShortVocativeSuffix: hasCue) {
                            return keyword
                        }
                    }
                }
            }
        }
        return nil
    }

    static func containsClassroomCalloutCue(in transcript: String, localeIdentifier: String) -> Bool {
        let cues: Set<String> = [
            "oku", "okusun", "okur", "okuyalim", "okuyalım", "okuyabilir",
            "devam", "sira", "sıra", "siradaki", "sıradaki",
            "kalk", "buyur", "buyurun", "arkadas", "arkadaş", "arkadaslar", "arkadaşlar",
            "kaldigimiz", "kaldığımız", "basla", "başla",
            "senden", "sende", "hocam", "soz", "söz", "mikrofon",
            "cevap", "soru", "dinliyoruz", "arka", "arkadaki", "ondeki", "öndeki"
        ]
        let tokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        return tokens.suffix(16).contains { tok in
            cues.contains(tok) || cues.contains(foldTurkishDiacritics(tok))
        }
    }

    /// Yalnızca PDF-dışı konuşmada AI onayına gönderilecek yüksek kaliteli yakın-ıska adayını tespit eder.
    /// Yerel 0 ms uyarı tetiklemez; yalnızca 3 harfte fonetik iskelet eşleşmesi veya 5+ harfte >=0.65 / baş-harf düşmesi varsa true döner.
    static func hasOffTextNearMissCandidate(
        in transcript: String,
        keywords: [String],
        localeIdentifier: String
    ) -> Bool {
        guard !keywords.isEmpty else { return false }
        let tokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        guard !tokens.isEmpty else { return false }
        let recent = Array(tokens.suffix(6))

        for keyword in keywords {
            let kwTokens = TextNormalizer.tokenizeTranscript(keyword, localeIdentifier: localeIdentifier)
            guard kwTokens.count == 1 else { continue }
            let kw = foldTurkishDiacritics(kwTokens[0])
            let kwSkel = TextNormalizer.phoneticSkeleton(kw)

            for rawTok in recent {
                guard !TextNormalizer.shortStopWords.contains(rawTok) else { continue }
                let tok = foldTurkishDiacritics(rawTok)
                if kw.count == 3 {
                    if tok.count == 3 {
                        if (kwSkel.count >= 2 && TextNormalizer.phoneticSkeleton(tok) == kwSkel)
                            || damerauSimilarity(tok, kw) >= 0.66 {
                            return true
                        }
                    }
                } else if kw.count >= 5 {
                    if tok.count >= 4 {
                        if damerauSimilarity(tok, kw) >= 0.65 || tok == String(kw.dropFirst()) {
                            return true
                        }
                        for suf in turkishVowelSuffixes where tok.hasSuffix(suf) {
                            let stripped = String(tok.dropLast(suf.count))
                            if stripped.count >= 4 && damerauSimilarity(stripped, kw) >= 0.65 {
                                return true
                            }
                        }
                    }
                }
            }
        }
        return false
    }

    /// Eşleşen tetik kelimenin aktif konum çevresindeki PDF metninde gerçekten geçip geçmediğini kontrol eder.
    /// PDF metninde yoksa (ör. öğretmen cümle bitiminde öğrenciyi çağırdıysa) AI beklemeden anında uyarır.
    private func isTriggerPresentInNearbyPDF(_ keyword: String) -> Bool {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return false }
        let kwTokens = TextNormalizer.tokenizeTranscript(keyword, localeIdentifier: settings.speechLanguage.rawValue)
        guard !kwTokens.isEmpty else { return false }

        let low = max(0, currentWordIndex - 4)
        let high = min(tokens.count - 1, currentWordIndex + 10)
        guard low <= high else { return false }

        let nearbyWords = tokens[low...high].map { $0.normalizedText }
        if kwTokens.count == 1 {
            let target = kwTokens[0]
            return nearbyWords.contains { Self.matchesSingleTriggerWord(spoken: $0, keyword: target, allowShortVocativeSuffix: false) }
        }
        let nearbyPhrase = Self.foldTurkishDiacritics(nearbyWords.joined(separator: " "))
        let targetPhrase = Self.foldTurkishDiacritics(kwTokens.joined(separator: " "))
        return nearbyPhrase.contains(targetPhrase)
    }

    /// Yapay zekânın kitap içi karakter ile sınıf içi çağrıyı ayırt edebilmesi için aktif kelime çevresinden kısa PDF kesiti çıkarır.
    private func nearbyPDFExcerpt(radius: Int = 18) -> String {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return "" }
        let clamped = max(0, min(currentWordIndex, tokens.count - 1))
        let low = max(0, clamped - radius)
        let high = min(tokens.count - 1, clamped + radius)
        guard low <= high else { return "" }
        let joined = tokens[low...high].map(\.rawText).joined(separator: " ")
        return String(joined.prefix(420))
    }

    func requestNotificationPermissionIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func dismissTurnAlert() {
        nameAlertDismissWorkItem?.cancel()
        nameAlertDismissWorkItem = nil
        vibrationBurstWorkItems.forEach { $0.cancel() }
        vibrationBurstWorkItems.removeAll()
        isNameAlertActive = false
        matchedTriggerWord = nil
        restoreStatusBannerAfterTurnAlert()
        refreshPiPCard()
    }

    private func restoreStatusBannerAfterTurnAlert() {
        if !isListening {
            statusBanner = "Dinleme duraklatıldı"
        } else if isOffTextSpeechDetected {
            statusBanner = "PDF dışı konuşma — metne dönülünce devam edecek"
        } else {
            statusBanner = "Dinleniyor..."
        }
    }

    func handleNotificationReturnToApp() {
        if pipManager.isPiPActive {
            pipManager.stopPiP()
        }
        isAppInForeground = true
        triggerReturnSpotlight()
    }

    func testTriggerAlert() {
        requestNotificationPermissionIfNeeded()
        lastTriggerAlertDate = .distantPast
        let sample = settings.parsedTriggerKeywords.first ?? "Test Uyarısı"
        fireTurnTriggerAlert(label: "‘\(sample)’ test uyarısı", bypassCooldown: true)
    }

    func fireTurnTriggerAlert(label: String, bypassCooldown: Bool = false) {
        let now = Date()
        if !bypassCooldown {
            guard now.timeIntervalSince(lastTriggerAlertDate) >= 4.5 else { return }
        }
        lastTriggerAlertDate = now
        resetTriggerRollingBuffer()
        matchedTriggerWord = label
        isNameAlertActive = true
        statusBanner = "Sıra sende: \(label)"
        refreshPiPCard()

        let isInBackground = (UIApplication.shared.applicationState != .active) || !isAppInForeground

        if settings.hapticsEnabled {
            if !isInBackground {
                let notifyGen = UINotificationFeedbackGenerator()
                notifyGen.prepare()
                notifyGen.notificationOccurred(.warning)
            }
            // Arka planda da güçlü sistem titreşimi (iptal edilebilir 3'lü darbe)
            vibrationBurstWorkItems.forEach { $0.cancel() }
            vibrationBurstWorkItems.removeAll()
            AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
            let pulse2 = DispatchWorkItem {
                if UIApplication.shared.applicationState == .active {
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                }
                AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
            }
            let pulse3 = DispatchWorkItem {
                AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
            }
            let isLargeHall = isAmphitheaterModeEnabled || (settings.classroomModeEnabled && settings.classroomSensitivity == .ultraDistant)
            if isLargeHall {
                let pulse4 = DispatchWorkItem {
                    if UIApplication.shared.applicationState == .active {
                        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                    }
                    AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)
                }
                vibrationBurstWorkItems = [pulse2, pulse3, pulse4]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: pulse2)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.90, execute: pulse3)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.35, execute: pulse4)
            } else {
                vibrationBurstWorkItems = [pulse2, pulse3]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: pulse2)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.90, execute: pulse3)
            }
        }

        // Uygulama dışındayken: PiP'i hemen kapat ve Time-Sensitive bildirimle titreşim + tek dokunuşta dönüş sağla
        if isInBackground {
            if pipManager.isPiPActive {
                pipManager.stopPiP()
            }
            postTurnAlertNotification(label: label, timestamp: now)
        } else if bypassCooldown {
            // Test butonuna basıldığında bildirim sisteminin çalıştığını da anında doğrula
            postTurnAlertNotification(label: label, timestamp: now)
        }

        nameAlertDismissWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.isNameAlertActive = false
            self.matchedTriggerWord = nil
            self.restoreStatusBannerAfterTurnAlert()
            self.refreshPiPCard()
        }
        nameAlertDismissWorkItem = work
        let bannerDuration: TimeInterval = (isAmphitheaterModeEnabled || (settings.classroomModeEnabled && settings.classroomSensitivity == .ultraDistant)) ? 8.0 : 6.0
        DispatchQueue.main.asyncAfter(deadline: .now() + bannerDuration, execute: work)
    }

    private func postTurnAlertNotification(label: String, timestamp: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Sıra Sende — t'Lectio"
        let activeTok = extractedDoc?.tokens[safe: currentWordIndex]
        let pageNum = (activeTok?.pageIndex ?? 0) + 1
        let wordPreview = activeTok?.rawText ?? ""
        content.body = wordPreview.isEmpty
            ? "\(label). Kaldığın yer: Sayfa \(pageNum). Uygulamaya dönmek için dokun."
            : "\(label). Sayfa \(pageNum), ‘\(wordPreview)’. Uygulamaya dönmek için dokun."
        content.sound = .default
        content.categoryIdentifier = TurnAlertNotificationDelegate.turnAlertCategoryID
        if #available(iOS 15.0, *) {
            content.interruptionLevel = .timeSensitive
            content.relevanceScore = 1.0
        }
        // 0.1 sn tetikleyici arka plan ses oturumunda SpringBoard teslimatını garanti eder
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "tlectio.turn.alert.\(Int(timestamp.timeIntervalSince1970 * 1000))",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    func checkTriggerKeywords(in transcript: String, didMatchPDF: Bool) {
        guard !isSimulating else { return }
        let keywords = settings.parsedTriggerKeywords
        guard !keywords.isEmpty else { return }
        let now = Date()
        let rollingTranscript = appendToTriggerRollingBuffer(transcript: transcript, now: now)
        guard now.timeIntervalSince(lastTriggerAlertDate) >= 4.5 else { return }

        let isLargeHall = isAmphitheaterModeEnabled || (settings.classroomModeEnabled && settings.classroomSensitivity == .ultraDistant)
        let windowSize = isLargeHall ? 36 : 24

        // Hem mevcut transkriptte hem de kısa Deepgram parçalarını birleştiren kayan pencerede ara
        let literalMatch = Self.findTriggeredKeyword(
            in: transcript,
            keywords: keywords,
            localeIdentifier: settings.speechLanguage.rawValue,
            maxWindowWords: windowSize
        ) ?? Self.findTriggeredKeyword(
            in: rollingTranscript,
            keywords: keywords,
            localeIdentifier: settings.speechLanguage.rawValue,
            maxWindowWords: windowSize
        )

        let inNearbyPDF = literalMatch.map { isTriggerPresentInNearbyPDF($0) } ?? false
        let hasCue = Self.containsClassroomCalloutCue(
            in: rollingTranscript,
            localeIdentifier: settings.speechLanguage.rawValue
        )

        // 1. PDF dışı konuşmada (didMatchPDF == false) veya PDF ile eşleşse bile tetik kelime yakın PDF metninde geçmiyorsa:
        //    AI ağ gecikmesi veya hız sınırı olmadan ANINDA (0 ms) uyar!
        if let matched = literalMatch, (!didMatchPDF || !inNearbyPDF) {
            fireTurnTriggerAlert(label: "‘\(matched)’ duyuldu")
            return
        }

        let useTurnAI = settings.geminiTriggerAssistEnabled && hasAnyTurnAIKey

        // 2. AI kapalıysa veya kayıtlı anahtar yoksa: kitap içi karakter tekrarında sessiz kal; çağrı ipucu varsa uyar
        if !useTurnAI {
            if let matched = literalMatch, (!inNearbyPDF || hasCue) {
                fireTurnTriggerAlert(label: "‘\(matched)’ duyuldu")
            }
            return
        }

        // 3. Çoklu Sağlayıcı Akıllı Sıra Algılama (Groq -> Cloudflare -> Gemini):
        //    - İsim gerçekten yakın PDF metninde geçiyorsa kitap içi karakter mi yoksa öğrenci mi ayırt eder.
        //    - İsim geçmediyse ama PDF dışı konuşmada sınıf çağrı ipucu ("sıradaki", "devam et") veya
        //      3/5/6 harfli tetik kelimeye fonetik yakın-ıska varsa yalnızca AI onayıyla (>= 0.78) doğrular.
        let hasOffTextCue = !didMatchPDF && hasCue
        let hasNearMiss = (!didMatchPDF && literalMatch == nil)
            && Self.hasOffTextNearMissCandidate(
                in: transcript,
                keywords: keywords,
                localeIdentifier: settings.speechLanguage.rawValue
            )
        guard literalMatch != nil || hasOffTextCue || hasNearMiss else { return }

        let tailKey = String(rollingTranscript.suffix(80)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tailKey.isEmpty, tailKey != lastGeminiCheckedTranscriptTail else { return }
        let aiCooldown: TimeInterval = hasNearMiss ? 2.5 : 6.0
        guard now.timeIntervalSince(lastGeminiTriggerCheckDate) >= aiCooldown else { return }
        guard inFlightTurnAITask == nil else { return }

        lastGeminiTriggerCheckDate = now
        lastGeminiCheckedTranscriptTail = tailKey

        let capturedEpoch = turnCheckEpoch
        let request = TurnTriggerRequest(
            transcript: rollingTranscript,
            studentKeywords: keywords,
            nearbyPDFExcerpt: nearbyPDFExcerpt(radius: 18),
            didMatchPDF: didMatchPDF,
            isOffTextSpeech: isOffTextSpeechDetected,
            literalMatch: literalMatch,
            languageCode: settings.speechLanguage.rawValue,
            preference: settings.turnAIProvider
        )
        let client = self.turnAIClient

        inFlightTurnAITask = Task { @MainActor [weak self] in
            defer {
                if let self, self.turnCheckEpoch == capturedEpoch {
                    self.inFlightTurnAITask = nil
                }
            }
            let outcome = await client.evaluateTurnTrigger(request)
            guard let self, !Task.isCancelled, self.turnCheckEpoch == capturedEpoch, self.isListening else { return }
            self.lastTurnAIDiagnostic = outcome.diagnostic.compactLabel

            if let decision = outcome.decision {
                let threshold: Double = (literalMatch != nil) ? 0.55 : 0.78
                if decision.detected && decision.confidence >= threshold {
                    let msg = decision.reason.isEmpty ? "Yapay zekâ sıranın sende olduğunu algıladı" : decision.reason
                    self.fireTurnTriggerAlert(label: msg)
                }
            } else if let fallbackMatch = literalMatch, (!inNearbyPDF || hasCue) {
                self.fireTurnTriggerAlert(label: "‘\(fallbackMatch)’ duyuldu")
            }
        }
    }

    func showTransientTrackingBanner(_ message: String, revertAfter seconds: TimeInterval = 3.0) {
        transientBannerResetWorkItem?.cancel()
        statusBanner = message
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            guard self.statusBanner == message else { return }
            if self.isListening && !self.isOffTextSpeechDetected && !self.isNameAlertActive {
                self.statusBanner = "Dinleniyor..."
            }
        }
        transientBannerResetWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

}
