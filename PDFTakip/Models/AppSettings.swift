import Foundation
import SwiftUI
import UIKit

enum ReaderTheme: String, CaseIterable, Identifiable, Codable {
    case light = "Açık"
    case dark = "Koyu"
    case sepia = "Sepya"

    var id: String { rawValue }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .sepia: return .light
        }
    }

    var backgroundColor: Color {
        switch self {
        case .light: return Color(.systemBackground)
        case .dark: return Color(red: 0.08, green: 0.09, blue: 0.11)
        case .sepia: return Color(red: 0.96, green: 0.93, blue: 0.86)
        }
    }

    var secondaryBackgroundColor: Color {
        switch self {
        case .light: return Color(.secondarySystemBackground)
        case .dark: return Color(red: 0.14, green: 0.15, blue: 0.18)
        case .sepia: return Color(red: 0.92, green: 0.87, blue: 0.78)
        }
    }

    var primaryTextColor: Color {
        switch self {
        case .light: return Color(.label)
        case .dark: return Color(red: 0.93, green: 0.94, blue: 0.96)
        case .sepia: return Color(red: 0.24, green: 0.19, blue: 0.13)
        }
    }

    var secondaryTextColor: Color {
        switch self {
        case .light: return Color(.secondaryLabel)
        case .dark: return Color(red: 0.65, green: 0.68, blue: 0.74)
        case .sepia: return Color(red: 0.45, green: 0.38, blue: 0.29)
        }
    }
}

enum HighlightColorOption: String, CaseIterable, Identifiable, Codable {
    case yellow = "Sarı"
    case green = "Yeşil"
    case blue = "Mavi"
    case red = "Kırmızı"
    case pink = "Pembe"
    case orange = "Turuncu"

    var id: String { rawValue }

    var swiftUIColor: Color {
        switch self {
        case .yellow: return Color(red: 1.0, green: 0.85, blue: 0.18)
        case .green: return Color(red: 0.28, green: 0.82, blue: 0.48)
        case .blue: return Color(red: 0.25, green: 0.62, blue: 0.98)
        case .red: return Color(red: 0.94, green: 0.24, blue: 0.24)
        case .pink: return Color(red: 0.98, green: 0.40, blue: 0.65)
        case .orange: return Color(red: 1.0, green: 0.58, blue: 0.18)
        }
    }

    var uiColor: UIColor {
        switch self {
        case .yellow: return UIColor(red: 1.0, green: 0.85, blue: 0.18, alpha: 1.0)
        case .green: return UIColor(red: 0.28, green: 0.82, blue: 0.48, alpha: 1.0)
        case .blue: return UIColor(red: 0.25, green: 0.62, blue: 0.98, alpha: 1.0)
        case .red: return UIColor(red: 0.94, green: 0.24, blue: 0.24, alpha: 1.0)
        case .pink: return UIColor(red: 0.98, green: 0.40, blue: 0.65, alpha: 1.0)
        case .orange: return UIColor(red: 1.0, green: 0.58, blue: 0.18, alpha: 1.0)
        }
    }
}

enum FocusFontDesign: String, CaseIterable, Identifiable, Codable {
    case serif = "Kitap (Serif)"
    case sans = "Modern (Sans)"
    case rounded = "Yuvarlak"
    case mono = "Eşit Aralıklı"

    var id: String { rawValue }

    var swiftUIDesign: Font.Design {
        switch self {
        case .serif: return .serif
        case .sans: return .default
        case .rounded: return .rounded
        case .mono: return .monospaced
        }
    }
}

enum HighlightStyleOption: String, CaseIterable, Identifiable, Codable {
    case filled = "Dolgulu"
    case underline = "Altı Çizili"
    case bordered = "Çerçeveli"

    var id: String { rawValue }
}

enum PiPLayoutMode: String, CaseIterable, Identifiable, Codable {
    case teleprompter = "Teleprompter"
    case largeWord = "Büyük Kelime"
    case inlineSentence = "Cümle Akışı"

    var id: String { rawValue }
}

enum PiPCardTheme: String, CaseIterable, Identifiable, Codable {
    case dark = "Koyu"
    case light = "Açık"
    case sepia = "Sepya"

    var id: String { rawValue }

    var backgroundUIColor: UIColor {
        switch self {
        case .dark: return UIColor(red: 0.09, green: 0.10, blue: 0.14, alpha: 1.0)
        case .light: return UIColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1.0)
        case .sepia: return UIColor(red: 0.95, green: 0.91, blue: 0.82, alpha: 1.0)
        }
    }

    var primaryTextUIColor: UIColor {
        switch self {
        case .dark: return UIColor(white: 0.92, alpha: 1.0)
        case .light: return UIColor(white: 0.12, alpha: 1.0)
        case .sepia: return UIColor(red: 0.22, green: 0.17, blue: 0.11, alpha: 1.0)
        }
    }

    var secondaryTextUIColor: UIColor {
        switch self {
        case .dark: return UIColor(white: 0.60, alpha: 1.0)
        case .light: return UIColor(white: 0.45, alpha: 1.0)
        case .sepia: return UIColor(red: 0.45, green: 0.37, blue: 0.28, alpha: 1.0)
        }
    }
}

enum LibraryThemeMode: String, CaseIterable, Identifiable, Codable {
    case light = "Açık"
    case dark = "Koyu"
    case sepia = "Sepya"

    var id: String { rawValue }
}

enum ClassroomSensitivityProfile: String, CaseIterable, Identifiable, Codable {
    case ultraDistant = "Ultra Hassas (Arka Sıra)"
    case balancedClassroom = "Dengeli Sınıf"
    case closeRange = "Yakın Mesafe"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ultraDistant: return "Yüksek Hassasiyet (Uzak)"
        case .balancedClassroom: return "Dengeli Sınıf"
        case .closeRange: return "Yakın Mesafe"
        }
    }
}

enum SpeechToleranceProfile: String, CaseIterable, Identifiable, Codable {
    case standard = "Standart"
    case articulatory = "Peltek / Harf Yutma"
    case maximum = "Maksimum Tolerans"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return "Standart"
        case .articulatory: return "Uyarlanabilir"
        case .maximum: return "Yüksek Tolerans"
        }
    }
}

enum AutoScrollBehavior: String, CaseIterable, Identifiable, Codable {
    case comfortable = "Akıllı Bant"
    case centered = "Satır Odaklı"
    case pageOnly = "Yalnızca Sayfa"

    var id: String { rawValue }
}

enum AutoZoomBehavior: String, CaseIterable, Identifiable, Codable {
    case preserveUser = "Manuel Ölçeği Koru"
    case smartReadingZoom = "Akıllı Yakınlaştırma"
    case fitWidth = "Sayfaya Sığdır"

    var id: String { rawValue }
}

enum AutoScrollSmoothness: String, CaseIterable, Identifiable, Codable {
    case fast = "Hızlı"
    case balanced = "Dengeli"
    case smooth = "Sinematik"

    var id: String { rawValue }

    var animationDuration: TimeInterval {
        switch self {
        case .fast: return 0.18
        case .balanced: return 0.34
        case .smooth: return 0.52
        }
    }
}

/// Sıra ve tetik uyarısı yapay zekâ sağlayıcı önceliği (yalnızca sıra uyarısı sistemi için).
enum TurnAIProviderPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto = "Otomatik (Önerilen)"
    case groq = "Groq"
    case cloudflare = "Cloudflare"
    case gemini = "Gemini"

    var id: String { rawValue }
}

/// Her tolerans modülünün tek tek açılıp kapatılabildiği ve ince ayarlanabildiği özelleştirilebilir motor yapılandırması.
struct SpeechToleranceTuning: Codable, Equatable {
    var letterConfusionEnabled: Bool = true
    var mispronunciationEnabled: Bool = true
    var wordSkipResilienceEnabled: Bool = true
    var maxSkippedWords: Int = 3
    var strictnessLevel: Double = 0.78
    var offTextDelaySeconds: Double = 4.0

    var activeModuleCount: Int {
        [
            letterConfusionEnabled,
            mispronunciationEnabled,
            wordSkipResilienceEnabled
        ].filter { $0 }.count
    }

    /// Hız ve doğruluk altın dengesi (Standart profil tabanı):
    /// Ağır artikülatör yolları kapalı (maksimum hız, sıfır yanlış sıçrama);
    /// yalnızca STT kaynaklı tek kelime atlama koruması (max 1) açık (%80 eşik, 4.0 sn).
    static let standardBaseline = SpeechToleranceTuning(
        letterConfusionEnabled: false,
        mispronunciationEnabled: false,
        wordSkipResilienceEnabled: true,
        maxSkippedWords: 1,
        strictnessLevel: 0.80,
        offTextDelaySeconds: 4.0
    )

    static let strict = SpeechToleranceTuning(
        letterConfusionEnabled: false,
        mispronunciationEnabled: false,
        wordSkipResilienceEnabled: false,
        maxSkippedWords: 1,
        strictnessLevel: 0.84,
        offTextDelaySeconds: 3.5
    )

    static let balanced = SpeechToleranceTuning()

    static let maximumSupport = SpeechToleranceTuning(
        letterConfusionEnabled: true,
        mispronunciationEnabled: true,
        wordSkipResilienceEnabled: true,
        maxSkippedWords: 4,
        strictnessLevel: 0.70,
        offTextDelaySeconds: 5.0
    )

    init(
        letterConfusionEnabled: Bool = true,
        mispronunciationEnabled: Bool = true,
        wordSkipResilienceEnabled: Bool = true,
        maxSkippedWords: Int = 3,
        strictnessLevel: Double = 0.78,
        offTextDelaySeconds: Double = 4.0
    ) {
        self.letterConfusionEnabled = letterConfusionEnabled
        self.mispronunciationEnabled = mispronunciationEnabled
        self.wordSkipResilienceEnabled = wordSkipResilienceEnabled
        self.maxSkippedWords = max(1, min(4, maxSkippedWords))
        self.strictnessLevel = max(0.65, min(0.92, strictnessLevel))
        self.offTextDelaySeconds = max(2.0, min(8.0, offTextDelaySeconds))
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        letterConfusionEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .letterConfusionEnabled)) ?? true
        mispronunciationEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .mispronunciationEnabled)) ?? true
        wordSkipResilienceEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .wordSkipResilienceEnabled)) ?? true
        maxSkippedWords = max(1, min(4, (try? c.decodeIfPresent(Int.self, forKey: .maxSkippedWords)) ?? 3))
        strictnessLevel = max(0.65, min(0.92, (try? c.decodeIfPresent(Double.self, forKey: .strictnessLevel)) ?? 0.78))
        offTextDelaySeconds = max(2.0, min(8.0, (try? c.decodeIfPresent(Double.self, forKey: .offTextDelaySeconds)) ?? 4.0))
    }
}

struct AppSettings: Codable, Equatable {
    var theme: ReaderTheme = .light
    var libraryTheme: LibraryThemeMode = .light
    var autoScrollPDF: Bool = true
    var autoScrollBehavior: AutoScrollBehavior = .comfortable
    var autoZoomBehavior: AutoZoomBehavior = .preserveUser
    var autoScrollSmoothness: AutoScrollSmoothness = .balanced
    var highlightColor: HighlightColorOption = .yellow
    var highlightStyle: HighlightStyleOption = .filled
    var focusFontDesign: FocusFontDesign = .serif
    var focusFontSize: Double = 22.0
    var focusLineSpacing: Double = 10.0
    var dimPastWords: Bool = true
    var keepScreenAwake: Bool = true
    var hapticsEnabled: Bool = true
    var pipTheme: PiPCardTheme = .dark
    var pipLayoutMode: PiPLayoutMode = .teleprompter
    var triggerKeywordsRaw: String = ""
    var geminiTriggerAssistEnabled: Bool = true
    var turnAIProvider: TurnAIProviderPreference = .auto

    /// Virgül veya satır sonuyla ayrılmış isim / tetik kelimeleri tekilleştirilmiş ve normalize edilmiş liste olarak döndürür.
    var parsedTriggerKeywords: [String] {
        let locale = Locale(identifier: speechLanguage.rawValue)
        var seen = Set<String>()
        var result: [String] = []
        let parts = triggerKeywordsRaw
            .components(separatedBy: CharacterSet(charactersIn: ",;").union(.newlines))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: locale) }
            .filter { $0.count >= 2 }
        for item in parts {
            if seen.insert(item).inserted {
                result.append(item)
            }
        }
        return result
    }

    mutating func addTriggerKeywords(_ rawInput: String) {
        let locale = Locale(identifier: speechLanguage.rawValue)
        let incoming = rawInput
            .components(separatedBy: CharacterSet(charactersIn: ",;").union(.newlines))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: locale) }
            .filter { $0.count >= 2 }
        guard !incoming.isEmpty else { return }
        var current = parsedTriggerKeywords
        var seen = Set(current)
        for item in incoming {
            if seen.insert(item).inserted {
                current.append(item)
            }
        }
        triggerKeywordsRaw = current.joined(separator: ", ")
    }

    mutating func removeTriggerKeyword(_ keyword: String) {
        let locale = Locale(identifier: speechLanguage.rawValue)
        let target = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: locale)
        let remaining = parsedTriggerKeywords.filter { $0 != target }
        triggerKeywordsRaw = remaining.joined(separator: ", ")
    }
    var autoFetchAIMeaning: Bool = true
    var speechLanguage: SpeechLanguage = .turkish
    var sttEngine: STTEngineMode = .appleAnalyzer
    var preferOnDeviceRecognition: Bool = true
    var requireOnDeviceRecognition: Bool = false
    var deepgramModel: DeepgramModelOption = .nova3
    var classroomModeEnabled: Bool = true
    var classroomSensitivity: ClassroomSensitivityProfile = .ultraDistant
    var enableHardwareNoiseSuppression: Bool = false
    var wideResyncEnabled: Bool = true
    var speechTolerance: SpeechToleranceProfile = .articulatory
    var customTolerance: SpeechToleranceTuning = .balanced
    var lookaheadWindowSize: Int = 8
    var simulatorWPM: Double = 150.0
    var simulatorSkipWords: Bool = false
    var showHiddenDiagnosticsHUD: Bool = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        theme = (try? c.decodeIfPresent(ReaderTheme.self, forKey: .theme)) ?? .light
        libraryTheme = (try? c.decodeIfPresent(LibraryThemeMode.self, forKey: .libraryTheme)) ?? .light
        autoScrollPDF = (try? c.decodeIfPresent(Bool.self, forKey: .autoScrollPDF)) ?? true
        autoScrollBehavior = (try? c.decodeIfPresent(AutoScrollBehavior.self, forKey: .autoScrollBehavior)) ?? .comfortable
        autoZoomBehavior = (try? c.decodeIfPresent(AutoZoomBehavior.self, forKey: .autoZoomBehavior)) ?? .preserveUser
        autoScrollSmoothness = (try? c.decodeIfPresent(AutoScrollSmoothness.self, forKey: .autoScrollSmoothness)) ?? .balanced
        highlightColor = (try? c.decodeIfPresent(HighlightColorOption.self, forKey: .highlightColor)) ?? .yellow
        highlightStyle = (try? c.decodeIfPresent(HighlightStyleOption.self, forKey: .highlightStyle)) ?? .filled
        focusFontDesign = (try? c.decodeIfPresent(FocusFontDesign.self, forKey: .focusFontDesign)) ?? .serif
        focusFontSize = (try? c.decodeIfPresent(Double.self, forKey: .focusFontSize)) ?? 22.0
        focusLineSpacing = (try? c.decodeIfPresent(Double.self, forKey: .focusLineSpacing)) ?? 10.0
        dimPastWords = (try? c.decodeIfPresent(Bool.self, forKey: .dimPastWords)) ?? true
        keepScreenAwake = (try? c.decodeIfPresent(Bool.self, forKey: .keepScreenAwake)) ?? true
        hapticsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled)) ?? true
        pipTheme = (try? c.decodeIfPresent(PiPCardTheme.self, forKey: .pipTheme)) ?? .dark
        pipLayoutMode = (try? c.decodeIfPresent(PiPLayoutMode.self, forKey: .pipLayoutMode)) ?? .teleprompter
        triggerKeywordsRaw = (try? c.decodeIfPresent(String.self, forKey: .triggerKeywordsRaw)) ?? ""
        geminiTriggerAssistEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .geminiTriggerAssistEnabled)) ?? true
        turnAIProvider = (try? c.decodeIfPresent(TurnAIProviderPreference.self, forKey: .turnAIProvider)) ?? .auto
        autoFetchAIMeaning = (try? c.decodeIfPresent(Bool.self, forKey: .autoFetchAIMeaning)) ?? true
        speechLanguage = (try? c.decodeIfPresent(SpeechLanguage.self, forKey: .speechLanguage)) ?? .turkish
        sttEngine = (try? c.decodeIfPresent(STTEngineMode.self, forKey: .sttEngine)) ?? .appleAnalyzer
        preferOnDeviceRecognition = (try? c.decodeIfPresent(Bool.self, forKey: .preferOnDeviceRecognition)) ?? true
        requireOnDeviceRecognition = (try? c.decodeIfPresent(Bool.self, forKey: .requireOnDeviceRecognition)) ?? false
        deepgramModel = (try? c.decodeIfPresent(DeepgramModelOption.self, forKey: .deepgramModel)) ?? .nova3
        classroomModeEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .classroomModeEnabled)) ?? true
        classroomSensitivity = (try? c.decodeIfPresent(ClassroomSensitivityProfile.self, forKey: .classroomSensitivity)) ?? .ultraDistant
        enableHardwareNoiseSuppression = (try? c.decodeIfPresent(Bool.self, forKey: .enableHardwareNoiseSuppression)) ?? false
        wideResyncEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .wideResyncEnabled)) ?? true
        speechTolerance = (try? c.decodeIfPresent(SpeechToleranceProfile.self, forKey: .speechTolerance)) ?? .articulatory
        customTolerance = (try? c.decodeIfPresent(SpeechToleranceTuning.self, forKey: .customTolerance)) ?? .balanced
        lookaheadWindowSize = (try? c.decodeIfPresent(Int.self, forKey: .lookaheadWindowSize)) ?? 8
        simulatorWPM = (try? c.decodeIfPresent(Double.self, forKey: .simulatorWPM)) ?? 150.0
        simulatorSkipWords = (try? c.decodeIfPresent(Bool.self, forKey: .simulatorSkipWords)) ?? false
        showHiddenDiagnosticsHUD = (try? c.decodeIfPresent(Bool.self, forKey: .showHiddenDiagnosticsHUD)) ?? false
    }

    /// Seçili Telaffuz Profili'ne göre aktif tolerans yapılandırmasını döndürür.
    var effectiveToleranceTuning: SpeechToleranceTuning {
        switch speechTolerance {
        case .standard:
            return .standardBaseline
        case .articulatory:
            return customTolerance
        case .maximum:
            return .maximumSupport
        }
    }
}
