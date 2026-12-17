import Foundation
import UIKit
import AudioToolbox
import UserNotifications

/// Sıra uyarısı (isim/tetik kelime), Gemini akıllı çağrı denetimi, bildirim/titreşim ve geçici durum çubuğu.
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

    private static let turkishVocativeSuffixes: [String] = [
        "cığım", "ciğim", "cuğum", "cüğüm", "cım", "cim", "cum", "cüm",
        "ım", "im", "um", "üm", "ya", "ye", "yı", "yi", "yu", "yü",
        "dan", "den", "tan", "ten", "ın", "in", "un", "ün",
        "la", "le", "lar", "ler", "sın", "sin", "sun", "sün",
        "a", "e", "ı", "i", "u", "ü"
    ]

    /// Transkriptte kullanıcının eklediği bir veya birden fazla isim/tetik kelimesini
    /// Türkçe hitap ekleri (Ahmetcim, Ahmet'im, Efecim), peltek telaffuz ve çok kelimeli ifadelerle yakalar.
    static func findTriggeredKeyword(in transcript: String, keywords: [String], localeIdentifier: String) -> String? {
        guard !keywords.isEmpty else { return nil }
        let locale = Locale(identifier: localeIdentifier)
        let recentTokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        guard !recentTokens.isEmpty else { return nil }
        let tailWords = Array(recentTokens.suffix(12))
        let tailPhrase = tailWords.joined(separator: " ")

        for keyword in keywords {
            let kwTokens = TextNormalizer.tokenizeTranscript(keyword, localeIdentifier: localeIdentifier)
            guard !kwTokens.isEmpty else { continue }

            if kwTokens.count >= 2 {
                let normPhrase = kwTokens.joined(separator: " ")
                if tailPhrase.contains(normPhrase) {
                    return keyword
                }
                // Çok kelimeli ifadelerde bulanık pencere eşleşmesi (örn. "devam et" <-> "devam edelim" / "devam etsene")
                if tailWords.count >= kwTokens.count {
                    for start in 0...(tailWords.count - kwTokens.count) {
                        var allMatched = true
                        for offset in 0..<kwTokens.count {
                            let spoken = tailWords[start + offset]
                            let target = kwTokens[offset]
                            let ok = spoken == target
                                || (target.count >= 2 && spoken.hasPrefix(target) && spoken.count <= target.count + 5)
                                || (target.count >= 4 && TextNormalizer.similarity(spoken, target) >= 0.80)
                                || (target.count >= 4 && SpeechArticulationEngine.similarity(spoken: spoken, target: target, profile: .articulatory) >= 0.82)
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
                for w in tailWords {
                    if w == lowerKw {
                        return keyword
                    }
                    // Türkçe hitap/çekim eki desteği (örn. "ahmet" <-> "ahmetcim", "efe" <-> "efecim", "mert" <-> "merte")
                    if lowerKw.count >= 3 && w.hasPrefix(lowerKw) {
                        let suffix = String(w.dropFirst(lowerKw.count))
                        if turkishVocativeSuffixes.contains(suffix) {
                            return keyword
                        }
                    }
                    // Yakın STT hatası veya peltek telaffuz toleransı
                    if lowerKw.count >= 4 {
                        if TextNormalizer.similarity(w, lowerKw) >= 0.82 {
                            return keyword
                        }
                        if SpeechArticulationEngine.similarity(spoken: w, target: lowerKw, profile: .articulatory) >= 0.84 {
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
            "oku", "okusun", "okur", "devam", "sira", "sıra", "siradaki", "sıradaki",
            "kalk", "buyur", "arkadas", "arkadaş", "kaldigimiz", "kaldığımız", "basla", "başla"
        ]
        let tokens = TextNormalizer.tokenizeTranscript(transcript, localeIdentifier: localeIdentifier)
        return tokens.suffix(12).contains { cues.contains($0) }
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
        refreshPiPCard()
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
            vibrationBurstWorkItems = [pulse2, pulse3]
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: pulse2)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.90, execute: pulse3)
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
            self?.isNameAlertActive = false
            self?.matchedTriggerWord = nil
            self?.refreshPiPCard()
        }
        nameAlertDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0, execute: work)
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
        guard now.timeIntervalSince(lastTriggerAlertDate) >= 4.5 else { return }

        let literalMatch = Self.findTriggeredKeyword(
            in: transcript,
            keywords: keywords,
            localeIdentifier: settings.speechLanguage.rawValue
        )

        let useGemini = settings.geminiTriggerAssistEnabled && hasGeminiKey

        // 1. Doğrudan tetik kelime yakalandıysa VE o an PDF metniyle eşleşmediyse (sınıf içi seslenme):
        //    Gemini ağ gecikmesi veya hız sınırı olmadan ANINDA (0 ms) uyar!
        if let matched = literalMatch, !didMatchPDF {
            fireTurnTriggerAlert(label: "‘\(matched)’ duyuldu")
            return
        }

        // 2. Gemini kapalıysa ve doğrudan eşleşme varsa (PDF içinde geçse bile) hemen uyar
        if !useGemini {
            if let matched = literalMatch {
                fireTurnTriggerAlert(label: "‘\(matched)’ duyuldu")
            }
            return
        }

        // 3. Gemini Akıllı Sıra Algılama:
        //    - İsim PDF metni içinde geçtiyse (didMatchPDF == true) kitap içi karakter mi yoksa öğrenci mi ayırt eder.
        //    - İsim geçmediyse ama sınıf çağrı ipucu ("sıradaki okusun", "devam et") varsa dolaylı çağrıyı yakalar.
        let hasCue = !didMatchPDF && Self.containsClassroomCalloutCue(
            in: transcript,
            localeIdentifier: settings.speechLanguage.rawValue
        )
        guard literalMatch != nil || hasCue else { return }

        let tailKey = String(transcript.suffix(80)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tailKey.isEmpty, tailKey != lastGeminiCheckedTranscriptTail else { return }
        guard now.timeIntervalSince(lastGeminiTriggerCheckDate) >= 3.5 else { return }

        lastGeminiTriggerCheckDate = now
        lastGeminiCheckedTranscriptTail = tailKey
        let aiService = self.classroomAIService

        Task { @MainActor [weak self] in
            guard let self else { return }
            if let decision = await aiService.evaluateClassroomTurnTrigger(
                transcript: transcript,
                studentKeywords: keywords
            ) {
                if decision.triggered {
                    let msg = decision.reason.isEmpty ? "Gemini sıranın sende olduğunu algıladı" : decision.reason
                    self.fireTurnTriggerAlert(label: msg)
                }
            } else if let fallbackMatch = literalMatch {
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
