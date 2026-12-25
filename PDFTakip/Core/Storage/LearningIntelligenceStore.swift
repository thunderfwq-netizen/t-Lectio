import Foundation

struct WordBehaviorMetric: Identifiable, Codable, Equatable {
    let id: String // normalized word
    var displayWord: String
    var documentID: String
    var pageNumber: Int
    var wordIndex: Int
    var skipCount: Int = 0
    var lowConfidenceCount: Int = 0
    var lookupCount: Int = 0
    var reviewStage: Int = 0 // 0: yeni, 1: 1 gün, 2: 3 gün, 3: 7 gün, 4: 14 gün
    var nextReviewDate: Date = Date()
    var lastSeenAt: Date = Date()

    static let difficultyFormulaDescription = "Zorluk Skoru = (Atlama × 3) + (Düşük Güven × 2) + (Sözlük Arama × 4)"

    var difficultyScore: Int {
        (skipCount * 3) + (lowConfidenceCount * 2) + (lookupCount * 4)
    }

    var difficultyBreakdown: String {
        "Atlama ×3 (\(skipCount)) + Düşük Güven ×2 (\(lowConfidenceCount)) + Sözlük ×4 (\(lookupCount)) = \(difficultyScore)"
    }
}

struct PagePauseMetric: Identifiable, Codable, Equatable {
    var id: String { "\(documentID)_\(pageNumber)" }
    let documentID: String
    let documentName: String
    let pageNumber: Int
    var totalPauseSeconds: TimeInterval = 0
    var pauseCount: Int = 0
}

struct DailyActivityMetric: Identifiable, Codable, Equatable {
    let id: String // yyyy-MM-dd
    let date: Date
    var minutesRead: Double = 0
    var wordsRead: Int = 0
}

struct LearningTelemetryData: Codable {
    var words: [String: WordBehaviorMetric] = [:]
    var pagePauses: [String: PagePauseMetric] = [:]
    var dailyActivity: [String: DailyActivityMetric] = [:]
}

struct PersonalRecommendation: Identifiable {
    let id = UUID()
    let iconName: String
    let title: String
    let detail: String
    let targetPage: Int?
    let targetWordIndex: Int?
}

struct LearningIntelligenceReport {
    let estimatedComprehensionPercent: Int
    let fluencyLabel: String
    let totalTrackedMinutes: Int
    let totalTrackedPages: Int
    let wpmTrendPercent: Int
    let latestWPM: Int
    let struggledWords: [WordBehaviorMetric]
    let repeatedLookupWords: [WordBehaviorMetric]
    let hesitationPages: [PagePauseMetric]
    let dueReviewWords: [WordBehaviorMetric]
    let recommendations: [PersonalRecommendation]
    let last7Days: [(label: String, minutes: Double, hasActivity: Bool)]
}

/// Kullanıcının okuma davranışlarını (zorlanılan kelimeler, sayfa duraklamaları, tekrarlı sözlük aramaları,
/// günlük alışkanlıklar) cihaz içinde atomik JSON olarak saklayıp davranışsal tahmin ve tekrar programı üretir.
final class LearningIntelligenceStore {
    private let ioQueue = DispatchQueue(label: "com.tlectio.learning.io", qos: .utility)
    private var data: LearningTelemetryData
    private var pendingWriteWorkItem: DispatchWorkItem?
    private let maxStoredWords = 1500

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let shortWeekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        f.locale = Locale(identifier: "tr_TR")
        return f
    }()

    private var fileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("tLectioStorage", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("learning_intelligence.json")
    }

    init() {
        let url = Self.staticFileURL()
        if let raw = try? Data(contentsOf: url) {
            if let decoded = try? JSONDecoder().decode(LearningTelemetryData.self, from: raw) {
                self.data = decoded
            } else {
                let backup = url.appendingPathExtension("corrupt")
                try? FileManager.default.removeItem(at: backup)
                try? FileManager.default.moveItem(at: url, to: backup)
                self.data = LearningTelemetryData()
            }
        } else {
            self.data = LearningTelemetryData()
        }
    }

    /// Ebbinghaus unutma eğrisine göre kelimenin anlık hatırlama gücünü (0-100%) hesaplar.
    static func retentionStrengthPercent(for metric: WordBehaviorMetric, now: Date = Date()) -> Int {
        let elapsedDays = max(0.0, now.timeIntervalSince(metric.lastSeenAt) / 86_400.0)
        let stabilityDays: Double = {
            switch max(0, metric.reviewStage) {
            case 0: return 1.0
            case 1: return 2.5
            case 2: return 6.0
            case 3: return 14.0
            default: return 30.0
            }
        }()
        let penalty = 1.0 + Double(min(10, metric.difficultyScore)) * 0.08
        let retention = exp(-(elapsedDays * penalty) / stabilityDays)
        return max(5, min(100, Int((retention * 100.0).rounded())))
    }

    private static func staticFileURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("tLectioStorage", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("learning_intelligence.json")
    }

    /// Yazım amplifikasyonunu önlemek için değişiklikleri 5 saniyelik toplu yazımlarda birleştirir.
    private func persist() {
        if data.words.count > maxStoredWords {
            let trimmed = data.words.values
                .sorted { $0.lastSeenAt > $1.lastSeenAt }
                .prefix(maxStoredWords)
            data.words = Dictionary(uniqueKeysWithValues: trimmed.map { ($0.id, $0) })
        }

        pendingWriteWorkItem?.cancel()
        let snapshot = data
        let url = fileURL
        let work = DispatchWorkItem {
            if let encoded = try? JSONEncoder().encode(snapshot) {
                try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
        }
        pendingWriteWorkItem = work
        ioQueue.asyncAfter(deadline: .now() + 5.0, execute: work)
    }

    /// Uygulama arka plana geçerken bekleyen öğrenme verilerini anında diske yazar.
    func flushNow() {
        pendingWriteWorkItem?.cancel()
        pendingWriteWorkItem = nil
        let snapshot = data
        let url = fileURL
        ioQueue.sync {
            if let encoded = try? JSONEncoder().encode(snapshot) {
                try? encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            }
        }
    }

    // MARK: - Davranış Kayıtları
    func recordWordDifficulty(token: WordToken, documentID: String, isSkip: Bool, isLowConfidence: Bool) {
        let key = token.normalizedText
        guard key.count >= 4, !TextNormalizer.shortStopWords.contains(key) else { return }

        var metric = data.words[key] ?? WordBehaviorMetric(
            id: key,
            displayWord: token.rawText.trimmingCharacters(in: .punctuationCharacters),
            documentID: documentID,
            pageNumber: token.pageIndex + 1,
            wordIndex: token.index
        )
        if isSkip { metric.skipCount += 1 }
        if isLowConfidence { metric.lowConfidenceCount += 1 }
        metric.pageNumber = token.pageIndex + 1
        metric.wordIndex = token.index
        metric.documentID = documentID
        metric.lastSeenAt = Date()
        data.words[key] = metric
        persist()
    }

    func recordWordLookup(token: WordToken, documentID: String) {
        let key = token.normalizedText
        guard !key.isEmpty else { return }

        var metric = data.words[key] ?? WordBehaviorMetric(
            id: key,
            displayWord: token.rawText.trimmingCharacters(in: .punctuationCharacters),
            documentID: documentID,
            pageNumber: token.pageIndex + 1,
            wordIndex: token.index
        )
        metric.lookupCount += 1
        metric.lastSeenAt = Date()
        metric.nextReviewDate = Date()
        data.words[key] = metric
        persist()
    }

    func recordPagePause(documentID: String, documentName: String, pageNumber: Int, pauseSeconds: TimeInterval) {
        guard pauseSeconds >= 4.0, pauseSeconds <= 180.0 else { return }
        let key = "\(documentID)_\(pageNumber)"
        var metric = data.pagePauses[key] ?? PagePauseMetric(
            documentID: documentID,
            documentName: documentName,
            pageNumber: pageNumber
        )
        metric.totalPauseSeconds += pauseSeconds
        metric.pauseCount += 1
        data.pagePauses[key] = metric
        persist()
    }

    func recordDailyReading(words: Int, seconds: TimeInterval) {
        guard words > 0 || seconds > 5 else { return }
        let now = Date()
        let dayKey = Self.dayFormatter.string(from: now)
        var entry = data.dailyActivity[dayKey] ?? DailyActivityMetric(id: dayKey, date: now)
        entry.wordsRead += words
        entry.minutesRead += (seconds / 60.0)
        data.dailyActivity[dayKey] = entry
        persist()
    }

    /// Aralıklı tekrar (Spaced Repetition): 1 gün -> 3 gün -> 7 gün -> 14 gün
    func markWordReviewed(wordKey: String) {
        guard var metric = data.words[wordKey] else { return }
        metric.reviewStage = min(4, metric.reviewStage + 1)
        let daysByStage = [1, 1, 3, 7, 14]
        let addDays = daysByStage[min(metric.reviewStage, daysByStage.count - 1)]
        metric.nextReviewDate = Calendar.current.date(byAdding: .day, value: addDays, to: Date()) ?? Date()
        metric.lastSeenAt = Date()
        data.words[wordKey] = metric
        persist()
    }

    func snapshotData() -> LearningTelemetryData {
        data
    }

    func restoreData(_ imported: LearningTelemetryData) {
        data = imported
        flushNow()
    }

    /// Disk işlemi PersistenceStore tarafından tamamlandıktan sonra bellek kopyasını günceller.
    func adoptRestoredData(_ imported: LearningTelemetryData) {
        pendingWriteWorkItem?.cancel()
        pendingWriteWorkItem = nil
        data = imported
    }

    func restoreDataSync(_ imported: LearningTelemetryData) throws {
        pendingWriteWorkItem?.cancel()
        pendingWriteWorkItem = nil
        let url = fileURL
        try ioQueue.sync {
            let encoded = try JSONEncoder().encode(imported)
            try encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        data = imported
    }

    func resetAllAnalytics() {
        data = LearningTelemetryData()
        persist()
    }

    // MARK: - Kişisel Analiz & Tahmin Raporu Üretici
    func generateReport(
        history: [ReadingSessionRecord],
        vocabulary: [VocabularyItem],
        currentStats: SessionStats,
        currentDoc: ExtractedPDFDocument?
    ) -> LearningIntelligenceReport {
        let allWords = Array(data.words.values)

        let struggled = allWords
            .filter { $0.skipCount > 0 || $0.lowConfidenceCount > 0 }
            .sorted { $0.difficultyScore > $1.difficultyScore }

        let repeatedLookups = allWords
            .filter { $0.lookupCount >= 2 }
            .sorted { $0.lookupCount > $1.lookupCount }

        let hesitationPages = Array(data.pagePauses.values)
            .sorted { $0.totalPauseSeconds > $1.totalPauseSeconds }

        let now = Date()
        let dueReviews = allWords
            .filter { ($0.lookupCount > 0 || $0.difficultyScore >= 3) && $0.nextReviewDate <= now }
            .sorted { $0.difficultyScore > $1.difficultyScore }

        // Son 7 günlük aktivite şeridi
        let cal = Calendar.current
        var last7: [(label: String, minutes: Double, hasActivity: Bool)] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            let dayDate = cal.date(byAdding: .day, value: -offset, to: now) ?? now
            let key = Self.dayFormatter.string(from: dayDate)
            let mins = data.dailyActivity[key]?.minutesRead ?? 0
            let label = Self.shortWeekdayFormatter.string(from: dayDate).prefix(3).capitalized
            last7.append((String(label), mins, mins >= 0.5))
        }

        // Toplam süre ve sayfa
        let historyMinutes = history.reduce(0.0) { $0 + ($1.durationSeconds / 60.0) }
        let liveMinutes = currentStats.elapsedSeconds / 60.0
        let totalMinutes = Int((historyMinutes + liveMinutes).rounded())
        let totalPages = history.reduce(0) { $0 + max(1, ($1.endPage - $1.startPage) + 1) }

        // WPM trendi (son oturum vs önceki oturumlar ortalaması)
        let latestWPM = currentStats.wordsPerMinute > 0 ? currentStats.wordsPerMinute : (history.first?.averageWPM ?? 0)
        var wpmTrend = 0
        if history.count >= 2 {
            let recent = Double(history.prefix(2).reduce(0) { $0 + $1.averageWPM }) / 2.0
            let earlierSlice = history.dropFirst(2).prefix(5)
            if !earlierSlice.isEmpty {
                let earlier = Double(earlierSlice.reduce(0) { $0 + $1.averageWPM }) / Double(earlierSlice.count)
                if earlier > 0 {
                    wpmTrend = Int(((recent - earlier) / earlier * 100.0).rounded())
                }
            }
        }

        // Davranışsal Tahmini Anlama & Akıcılık Skoru (kesin sınav değildir; davranış göstergesidir)
        let baseConfidence = currentStats.averageMatchConfidence > 0
            ? currentStats.averageMatchConfidence
            : (history.first?.averageConfidence ?? 0.85)
        let totalWordsSample = max(20, currentStats.wordsReadInSession + history.prefix(5).reduce(0) { $0 + $1.wordsRead })
        let skipPenalty = min(22.0, (Double(currentStats.skippedIndices.count) / Double(totalWordsSample)) * 100.0 * 1.4)
        let pausePenalty = min(18.0, Double(hesitationPages.prefix(3).reduce(0) { $0 + $1.pauseCount }) * 1.8)
        let lookupPenalty = min(15.0, Double(repeatedLookups.count) * 2.5)

        let rawScore = (baseConfidence * 100.0) - skipPenalty - pausePenalty - lookupPenalty
        let clampedScore = max(25, min(98, Int(rawScore.rounded())))

        let fluencyLabel: String
        switch clampedScore {
        case 85...100: fluencyLabel = "Yüksek Akıcılık Tahmini"
        case 68..<85: fluencyLabel = "Dengeli Okuma Akışı"
        case 50..<68: fluencyLabel = "Yoğun / Dikkat Gerektiren Metin"
        default: fluencyLabel = "Tekrar ve Yavaş Okuma Önerilir"
        }

        // Kişiye Özel Öneriler
        var recs: [PersonalRecommendation] = []
        if let topPage = hesitationPages.first {
            recs.append(PersonalRecommendation(
                iconName: "pause.circle",
                title: "Sayfa \(topPage.pageNumber) için kısa tekrar",
                detail: "Bu sayfada toplam \(Int(topPage.totalPauseSeconds)) sn duraklama tespit edildi. Odak modunda bir kez daha gözden geçirmeniz akıcılığı artırabilir.",
                targetPage: topPage.pageNumber,
                targetWordIndex: nil
            ))
        }
        if let topWord = repeatedLookups.first {
            recs.append(PersonalRecommendation(
                iconName: "arrow.triangle.2.circlepath",
                title: "‘\(topWord.displayWord)’ kelimesini pekiştirin",
                detail: "Bu kelimenin anlamını \(topWord.lookupCount) kez incelediniz. Bugünkü aralıklı tekrar listesine öncelikli olarak eklendi.",
                targetPage: topWord.pageNumber,
                targetWordIndex: topWord.wordIndex
            ))
        }
        if let hardWord = struggled.first, hardWord.id != repeatedLookups.first?.id {
            recs.append(PersonalRecommendation(
                iconName: "waveform.path.ecg",
                title: "Zorlanılan kelimelere odaklanın",
                detail: "‘\(hardWord.displayWord)’ gibi uzun veya nadir kelimelerde sesli okumada takılma/atlama gözlendi. Okuma hızınızı biraz düşürerek telaffuzu netleştirebilirsiniz.",
                targetPage: hardWord.pageNumber,
                targetWordIndex: hardWord.wordIndex
            ))
        }
        if wpmTrend <= -8 {
            recs.append(PersonalRecommendation(
                iconName: "gauge.with.dots.needle.33percent",
                title: "Okuma temponuzda yavaşlama var",
                detail: "Son oturumlarda hızınız önceki ortalamaya göre %\(abs(wpmTrend)) düştü. Daha ağır bir bölüme geçmiş olabilirsiniz; Odak modunda yazı boyutunu 2 pt büyütmeyi deneyin.",
                targetPage: nil,
                targetWordIndex: nil
            ))
        } else if recs.isEmpty {
            recs.append(PersonalRecommendation(
                iconName: "checkmark.seal",
                title: "Düzenli okuma verisi toplanıyor",
                detail: "Birkaç sayfa sesli okuma yaptıkça ve kelimelerin anlamlarına baktıkça kişisel zorlanma haritanız ve 1-3-7 günlük tekrar programınız burada otomatik oluşacaktır.",
                targetPage: nil,
                targetWordIndex: nil
            ))
        }

        return LearningIntelligenceReport(
            estimatedComprehensionPercent: clampedScore,
            fluencyLabel: fluencyLabel,
            totalTrackedMinutes: totalMinutes,
            totalTrackedPages: totalPages,
            wpmTrendPercent: wpmTrend,
            latestWPM: latestWPM,
            struggledWords: Array(struggled.prefix(8)),
            repeatedLookupWords: Array(repeatedLookups.prefix(8)),
            hesitationPages: Array(hesitationPages.prefix(6)),
            dueReviewWords: Array(dueReviews.prefix(10)),
            recommendations: recs,
            last7Days: last7
        )
    }
}
