import Foundation
import SwiftUI
import UIKit
import QuartzCore

/// PiP mini kart senkronizasyonu, ScenePhase yaşam döngüsü, sesli takip başlatma/durdurma,
/// kelime eşleştirme boru hattı ve dokunarak atlama koordinasyonu.
@MainActor
extension ReaderViewModel {
    // MARK: - PiP Küçük Kart
    func togglePiPMiniCard() {
        refreshPiPCard()
        pipManager.togglePiP()
    }

    func refreshPiPCard() {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else {
            pipManager.updateCard(
                previousWords: "",
                activeWord: "PDF Seçin",
                nextWords: "Başlatınca kelime takibi burada görünür",
                pageInfo: "0 / 0",
                progress: 0.0,
                wpm: 0,
                isListening: false,
                highlightColor: settings.highlightColor.uiColor,
                cardTheme: settings.pipTheme,
                layoutMode: settings.pipLayoutMode
            )
            return
        }

        let idx = max(0, min(currentWordIndex, tokens.count - 1))
        let prevStart = max(0, idx - 4)
        let prevStr = prevStart < idx ? tokens[prevStart..<idx].map(\.rawText).joined(separator: " ") : ""
        let activeStr = tokens[idx].rawText
        let nextEnd = min(tokens.count, idx + 9)
        let nextStr = (idx + 1) < nextEnd ? tokens[(idx + 1)..<nextEnd].map(\.rawText).joined(separator: " ") : ""
        let pageInfo = "\(tokens[idx].pageIndex + 1) / \(extractedDoc?.pageCount ?? 1)"

        pipManager.updateCard(
            previousWords: prevStr,
            activeWord: activeStr,
            nextWords: nextStr,
            pageInfo: pageInfo,
            progress: progressPercentage,
            wpm: stats.wordsPerMinute,
            isListening: isListening || isSimulating,
            highlightColor: settings.highlightColor.uiColor,
            cardTheme: settings.pipTheme,
            layoutMode: settings.pipLayoutMode,
            alertBannerText: isNameAlertActive ? "SIRA SENDE" : (isOffTextSpeechDetected ? "PDF DIŞI KONUŞMA" : nil)
        )
        pipManager.invalidatePlaybackState()
    }

    // MARK: - ScenePhase (Arka Plan / Ön Plan Optimizasyonu)
    func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            let wasBackgrounded = !isAppInForeground
            isAppInForeground = true
            if uiSyncedWordIndex != currentWordIndex {
                uiSyncedWordIndex = currentWordIndex
            }
            if wasBackgrounded && extractedDoc != nil {
                triggerReturnSpotlight()
            }
            speechPipeline.prewarmDeepgramIfNeeded(settings: settings)
        case .inactive, .background:
            isAppInForeground = false
            saveProgressNow()
            persistence.flush()
            learningStore.flushNow()
        @unknown default:
            break
        }
    }


    func syncIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = settings.keepScreenAwake && (isListening || isSimulating)
    }

    // MARK: - Sesli Takip Başlat / Durdur
    func toggleListening() {
        if isListening { stopListening() } else { startListening() }
    }

    func startListening() {
        guard extractedDoc != nil else {
            presentAlert("Lütfen önce bir PDF dosyası seçin.")
            return
        }
        if isSimulating { stopSimulation() }
        if !settings.parsedTriggerKeywords.isEmpty {
            requestNotificationPermissionIfNeeded()
        }
        matcher.resetTranscriptBuffer()
        resetTriggerRollingBuffer()
        let turkishLocale = Locale(identifier: "tr_TR")
        let triggerKeyterms = settings.parsedTriggerKeywords
            .flatMap { $0.split(separator: " ").map(String.init) }
            .filter { $0.count >= 3 }
            .map { Self.turkishTitleCase($0, locale: turkishLocale) }
        var combinedKeyterms: [String] = []
        var seenKt = Set<String>()
        // Tüm PDF keyterm'lerini (29+) koruyarak tetik isimlerini Title Case öncelikle başa ekle (500-token sınırının <%10'u)
        for term in Array(triggerKeyterms.prefix(10)) + documentKeyterms {
            let key = term.lowercased(with: turkishLocale)
            if seenKt.insert(key).inserted {
                combinedKeyterms.append(term)
                if combinedKeyterms.count >= 45 { break }
            }
        }
        let combinedHints = Array((Array(triggerKeyterms.prefix(6)) + upcomingWords(limit: 30)).prefix(35))
        speechPipeline.start(
            settings: settings,
            documentKeyterms: combinedKeyterms,
            initialContextualHints: combinedHints
        )
    }

    func stopListening() {
        resetTriggerRollingBuffer()
        speechPipeline.stop(keepSessionForPiP: isPiPActive)
    }

    func stopAllTracking() {
        if isListening { stopListening() }
        if isSimulating { stopSimulation() }
    }


    // MARK: - Kelime Eşleştirme
    func handleIncomingTranscript(_ transcript: String, isFinal: Bool = true) {
        let pipelineStart = CFAbsoluteTimeGetCurrent()
        guard extractedDoc != nil else { return }
        if Date() < jumpCooldownUntil {
            checkTriggerKeywords(in: transcript, didMatchPDF: false)
            return
        }
        stats.lastTranscriptPreview = String(transcript.suffix(56))
        let wasOffText = isOffTextSpeechDetected
        guard let update = matcher.processTranscript(transcript, isFinal: isFinal) else {
            let nowOffText = (matcher.trackingState == .offTextSpeech)
            if nowOffText != isOffTextSpeechDetected {
                isOffTextSpeechDetected = nowOffText
                if nowOffText && !isNameAlertActive {
                    transientBannerResetWorkItem?.cancel()
                    statusBanner = "PDF dışı konuşma — metne dönülünce devam edecek"
                }
                refreshPiPCard()
            } else if matcher.trackingState == .recoveringFromStall && !isNameAlertActive {
                transientBannerResetWorkItem?.cancel()
                statusBanner = "Konum metinde aranıyor..."
            }
            checkTriggerKeywords(in: transcript, didMatchPDF: false)
            return
        }
        if wasOffText || isOffTextSpeechDetected {
            isOffTextSpeechDetected = false
        }
        if update.wasWideResync && !isNameAlertActive {
            let pageNum = (extractedDoc?.tokens[safe: update.newWordIndex]?.pageIndex ?? 0) + 1
            showTransientTrackingBanner("Konum yeniden yakalandı (Sayfa \(pageNum))")
        } else if wasOffText && !isNameAlertActive {
            showTransientTrackingBanner("Metne dönüldü — takip devam ediyor")
        }

        let previousPageIndex = extractedDoc?.tokens[safe: currentWordIndex]?.pageIndex
        currentWordIndex = update.newWordIndex
        if isAppInForeground {
            uiSyncedWordIndex = currentWordIndex
        }
        checkTriggerKeywords(in: transcript, didMatchPDF: true)

        if pipManager.isPiPActive {
            refreshPiPCard()
        }
        let pipelineMs = (CFAbsoluteTimeGetCurrent() - pipelineStart) * 1000.0
        lastPipelineLatencyMs = pipelineMs
        averagePipelineLatencyMs = averagePipelineLatencyMs == 0 ? pipelineMs : (0.25 * pipelineMs + 0.75 * averagePipelineLatencyMs)

        let now = Date()
        let newPageIndex = extractedDoc?.tokens[safe: update.newWordIndex]?.pageIndex
        if let doc = extractedDoc {
            if let prevDate = lastWordAdvanceDate,
               let activeTok = doc.tokens[safe: update.newWordIndex] {
                let pause = now.timeIntervalSince(prevDate)
                if pause >= 4.0 {
                    learningStore.recordPagePause(
                        documentID: doc.documentID,
                        documentName: doc.fileName,
                        pageNumber: activeTok.pageIndex + 1,
                        pauseSeconds: pause
                    )
                }
            }
            if update.confidence < 0.78, let tok = doc.tokens[safe: update.newWordIndex] {
                learningStore.recordWordDifficulty(token: tok, documentID: doc.documentID, isSkip: false, isLowConfidence: true)
            }
            if !update.wasWideResync {
                for skippedIdx in update.newlySkippedIndices {
                    if let skippedTok = doc.tokens[safe: skippedIdx] {
                        learningStore.recordWordDifficulty(token: skippedTok, documentID: doc.documentID, isSkip: true, isLowConfidence: false)
                    }
                }
            }
        }
        lastWordAdvanceDate = now

        if update.wasWideResync, let token = extractedDoc?.tokens[safe: update.newWordIndex] {
            statusBanner = "Sınıf otomatik yakalandı: S.\(token.pageIndex + 1) • ‘\(token.rawText)’"
        }
        stats.wordsReadInSession += update.newlyAdvancedCount
        stats.lastMatchConfidence = update.confidence
        stats.cumulativeConfidence += update.confidence
        stats.matchEventCount += 1
        stats.rejectedFalseMatches = matcher.rejectedFalseMatchesCount

        if !update.newlySkippedIndices.isEmpty {
            for idx in update.newlySkippedIndices where skippedIndexSet.insert(idx).inserted {
                stats.skippedIndices.append(idx)
            }
        }

        let didChangePage = (previousPageIndex != nil && newPageIndex != nil && previousPageIndex != newPageIndex)
        if !settings.sttEngine.isCloudProvider
            && (didChangePage || (settings.sttEngine == .appleSpeech && currentWordIndex % 8 == 0)) {
            pushContextualHints()
        }
        if didChangePage || now.timeIntervalSince(lastProgressSaveDate) > 15.0 {
            saveProgressNow()
        }
        if let total = extractedDoc?.tokens.count, total > 0, currentWordIndex >= total - 1 {
            if isListening { stopListening() }
            statusBanner = "Belge sonuna ulaşıldı"
        }
    }

    func upcomingWords(limit: Int) -> [String] {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return [] }
        let start = max(0, currentWordIndex)
        let end = min(tokens.count, start + limit)
        guard start < end else { return [] }
        return tokens[start..<end].map(\.rawText)
    }

    func pushContextualHints() {
        speechPipeline.updateContextualHints(upcomingWords(limit: 35))
    }

    // MARK: - Dokunarak Atlama
    func jumpToWord(index: Int, announce: Bool = true) {
        guard let tokens = extractedDoc?.tokens, !tokens.isEmpty else { return }
        let clamped = max(0, min(index, tokens.count - 1))
        currentWordIndex = clamped
        uiSyncedWordIndex = clamped
        lastWordAdvanceDate = nil
        jumpCooldownUntil = Date().addingTimeInterval(0.35)
        matcher.jump(to: clamped)
        isOffTextSpeechDetected = false
        pushContextualHints()
        saveProgressNow()
        refreshPiPCard()

        if settings.hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        if announce {
            let token = tokens[clamped]
            statusBanner = "Başlangıç: S.\(token.pageIndex + 1) • ‘\(token.rawText)’"
        }
    }
}
