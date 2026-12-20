import Foundation

enum ReaderViewMode: String, CaseIterable, Identifiable {
    case pdf = "PDF"
    case focus = "Odak"

    var id: String { rawValue }
    var iconName: String {
        switch self {
        case .pdf: return "doc.richtext"
        case .focus: return "text.alignleft"
        }
    }
}

enum STTEngineMode: String, CaseIterable, Identifiable, Codable {
    case appleAnalyzer = "Apple Yeni Nesil (iOS 26/27)"
    case appleSpeech = "Apple Klasik (iOS 16+)"
    case deepgramCloud = "Deepgram Nova-3 (Pro)"
    case speechmatics = "Speechmatics (Linden/Melia)"
    case assemblyAI = "AssemblyAI (3.7 Realtime)"
    case googleCloudSTT = "Google Cloud STT"
    case gladia = "Gladia (AB Sunucu)"
    case azureSpeech = "Azure AI Speech"
    case elevenLabsScribe = "ElevenLabs Scribe"

    var id: String { rawValue }

    var isCloudProvider: Bool {
        switch self {
        case .appleAnalyzer, .appleSpeech:
            return false
        case .deepgramCloud, .speechmatics, .assemblyAI, .googleCloudSTT, .gladia, .azureSpeech, .elevenLabsScribe:
            return true
        }
    }

    var requiresRegion: Bool {
        self == .azureSpeech
    }

    var keyAccountName: String? {
        switch self {
        case .appleAnalyzer, .appleSpeech: return nil
        case .deepgramCloud: return "deepgram_api_key"
        case .speechmatics: return "speechmatics_api_key"
        case .assemblyAI: return "assemblyai_api_key"
        case .googleCloudSTT: return "google_cloud_stt_api_key"
        case .gladia: return "gladia_api_key"
        case .azureSpeech: return "azure_speech_api_key"
        case .elevenLabsScribe: return "elevenlabs_scribe_api_key"
        }
    }

    var shortDisplayName: String {
        switch self {
        case .appleAnalyzer: return "Apple"
        case .appleSpeech: return "Apple Klasik"
        case .deepgramCloud: return "Deepgram"
        case .speechmatics: return "Speechmatics"
        case .assemblyAI: return "AssemblyAI"
        case .googleCloudSTT: return "Google Cloud"
        case .gladia: return "Gladia"
        case .azureSpeech: return "Azure Speech"
        case .elevenLabsScribe: return "ElevenLabs"
        }
    }

    var apiKeyPlaceholder: String {
        switch self {
        case .appleAnalyzer, .appleSpeech: return ""
        case .deepgramCloud: return "Deepgram API Anahtarı"
        case .speechmatics: return "Speechmatics API Anahtarı"
        case .assemblyAI: return "AssemblyAI API Anahtarı"
        case .googleCloudSTT: return "Google Cloud API Anahtarı (AIza...)"
        case .gladia: return "Gladia API Anahtarı"
        case .azureSpeech: return "Azure Speech Anahtarı (Key 1)"
        case .elevenLabsScribe: return "ElevenLabs API Anahtarı (sk_...)"
        }
    }

    var apiKeyConsoleURL: URL? {
        switch self {
        case .appleAnalyzer, .appleSpeech: return nil
        case .deepgramCloud: return URL(string: "https://console.deepgram.com/")
        case .speechmatics: return URL(string: "https://portal.speechmatics.com/")
        case .assemblyAI: return URL(string: "https://www.assemblyai.com/app")
        case .googleCloudSTT: return URL(string: "https://console.cloud.google.com/apis/credentials")
        case .gladia: return URL(string: "https://app.gladia.io/")
        case .azureSpeech: return URL(string: "https://portal.azure.com/")
        case .elevenLabsScribe: return URL(string: "https://elevenlabs.io/app/settings/api-keys")
        }
    }

    var billingDashboardURL: URL? {
        switch self {
        case .appleAnalyzer, .appleSpeech: return nil
        case .deepgramCloud: return URL(string: "https://console.deepgram.com/")
        case .speechmatics: return URL(string: "https://portal.speechmatics.com/")
        case .assemblyAI: return URL(string: "https://www.assemblyai.com/app/account/billing")
        case .googleCloudSTT: return URL(string: "https://console.cloud.google.com/billing")
        case .gladia: return URL(string: "https://app.gladia.io/")
        case .azureSpeech: return URL(string: "https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/overview")
        case .elevenLabsScribe: return URL(string: "https://elevenlabs.io/app/subscription")
        }
    }

    var apiKeyGuideText: String {
        switch self {
        case .appleAnalyzer, .appleSpeech:
            return "Cihaz içi Apple motoru için API anahtarı gerekmez."
        case .deepgramCloud:
            return "Deepgram Console → API Keys → Create a New API Key yolundan kopyala."
        case .speechmatics:
            return "Speechmatics Portal → Manage Access → Generate API Key yolundan kopyala."
        case .assemblyAI:
            return "AssemblyAI Dashboard ana ekranındaki API Key alanından kopyala (kart gerekmez)."
        case .googleCloudSTT:
            return "Google Cloud Console → Speech-to-Text API'yi aç → Credentials → Create API Key."
        case .gladia:
            return "Gladia Dashboard → Account / API Keys bölümünden anahtarını kopyala."
        case .azureSpeech:
            return "Azure Portal → Speech kaynağı (F0 ücretsiz plan) → Keys and Endpoint → Key 1 ve Bölge."
        case .elevenLabsScribe:
            return "ElevenLabs → Profile → API Keys → Create API Key (Speech-to-Text yetkisi açık)."
        }
    }

    var freeTierBadge: String {
        switch self {
        case .appleAnalyzer, .appleSpeech:
            return "Ücretsiz • Cihaz içi sınırsız kullanım"
        case .deepgramCloud:
            return "$200 tek seferlik kredi • ~690 saat canlı"
        case .speechmatics:
            return "$100 tek seferlik kredi • ~330–500 saat (Linden/Melia)"
        case .assemblyAI:
            return "$50 tek seferlik kredi • ~166 saat (Kart istemiyor)"
        case .googleCloudSTT:
            return "Aylık 60 dk + yeni hesap $300 • ~312 saat ($0,96/saat)"
        case .gladia:
            return "€50 ücretsiz kredi • ~73–130 saat (AB sunucusu)"
        case .azureSpeech:
            return "Aylık 5 saat ücretsiz (F0 planı, her ay yenilenir)"
        case .elevenLabsScribe:
            return "Aylık 10.000 kredi • ~25–30 dk/ay (devretmez)"
        }
    }

    var estimatedHourlyCostUSD: Double {
        switch self {
        case .appleAnalyzer, .appleSpeech: return 0.0
        case .deepgramCloud: return 0.29
        case .speechmatics: return 0.25
        case .assemblyAI: return 0.30
        case .googleCloudSTT: return 0.96
        case .gladia: return 0.42
        case .azureSpeech: return 1.00
        case .elevenLabsScribe: return 0.22
        }
    }

    var defaultFreeLimitMinutes: Double {
        switch self {
        case .appleAnalyzer, .appleSpeech: return 0
        case .deepgramCloud: return 41_400
        case .speechmatics: return 24_000
        case .assemblyAI: return 9_960
        case .googleCloudSTT: return 18_720
        case .gladia: return 6_000
        case .azureSpeech: return 300
        case .elevenLabsScribe: return 28
        }
    }

    var supportsLiveQuotaCheck: Bool {
        self == .elevenLabsScribe
    }
}

enum DeepgramModelOption: String, CaseIterable, Identifiable, Codable {
    case nova3 = "nova-3"
    case nova2 = "nova-2"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .nova3: return "Nova-3 (En Hızlı & Doğru)"
        case .nova2: return "Nova-2 (Yedek)"
        }
    }
}

enum SpeechLanguage: String, CaseIterable, Identifiable, Codable {
    case turkish = "tr-TR"
    case englishUS = "en-US"
    case englishGB = "en-GB"
    case german = "de-DE"
    case french = "fr-FR"
    case spanish = "es-ES"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .turkish: return "Türkçe (tr-TR)"
        case .englishUS: return "İngilizce - ABD (en-US)"
        case .englishGB: return "İngilizce - Birleşik Krallık (en-GB)"
        case .german: return "Almanca (de-DE)"
        case .french: return "Fransızca (fr-FR)"
        case .spanish: return "İspanyolca (es-ES)"
        }
    }

    var deepgramCode: String {
        switch self {
        case .turkish: return "tr"
        case .englishUS, .englishGB: return "en"
        case .german: return "de"
        case .french: return "fr"
        case .spanish: return "es"
        }
    }
}

struct SavedReadingProgress: Codable {
    let documentID: String
    let fileName: String
    var currentWordIndex: Int
    var currentPageIndex: Int
    var totalWordsRead: Int
    var lastUpdated: Date
}

struct ReadingSessionRecord: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let documentName: String
    let wordsRead: Int
    let durationSeconds: TimeInterval
    let averageWPM: Int
    let averageConfidence: Double
    let startPage: Int
    let endPage: Int

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        documentName: String,
        wordsRead: Int,
        durationSeconds: TimeInterval,
        averageWPM: Int,
        averageConfidence: Double,
        startPage: Int,
        endPage: Int
    ) {
        self.id = id
        self.date = date
        self.documentName = documentName
        self.wordsRead = wordsRead
        self.durationSeconds = durationSeconds
        self.averageWPM = averageWPM
        self.averageConfidence = averageConfidence
        self.startPage = startPage
        self.endPage = endPage
    }
}

struct SessionStats {
    var wordsReadInSession: Int = 0
    var elapsedSeconds: TimeInterval = 0
    var skippedIndices: [Int] = []
    var sessionRotationsCount: Int = 0
    var lastTranscriptPreview: String = ""
    var lastMatchConfidence: Double = 0.0
    var cumulativeConfidence: Double = 0.0
    var matchEventCount: Int = 0
    var rejectedFalseMatches: Int = 0
    var sessionStartPage: Int = 1

    var averageMatchConfidence: Double {
        guard matchEventCount > 0 else { return 0.0 }
        return cumulativeConfidence / Double(matchEventCount)
    }

    var wordsPerMinute: Int {
        guard elapsedSeconds >= 3 else { return 0 }
        let minutes = elapsedSeconds / 60.0
        return Int((Double(wordsReadInSession) / minutes).rounded())
    }

    var formattedDuration: String {
        let total = Int(elapsedSeconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
