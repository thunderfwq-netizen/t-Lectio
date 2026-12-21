# Changelog

Bu dosya **t'Lectio iOS** projesindeki önemli değişiklikleri [Keep a Changelog](https://keepachangelog.com/tr/1.1.0/) biçiminde belgeler.

## [1.0.1] 2026-21-12

### Added
- **Çoklu Bulut STT Sağlayıcıları:** Deepgram Nova-3'e ek olarak 6 bulut konuşma tanıma sağlayıcısı (`Speechmatics`, `AssemblyAI`, `Google Cloud STT`, `Gladia`, `Azure AI Speech`, `ElevenLabs Scribe`), tek motorlu API anahtarı yönetimi, resmi konsol kısayolları ve yerel harcama/kota takipçisi (`CloudSTTUsageStore`).
- **Büyük Amfi Modu (900+ Kişi):** Tek dokunuşla açılıp kapandığında önceki tüm ayarları geri yükleyen uzak ses profili.
- **Kısmi (`isFinal`) Transkript Koruması:** `SpeechPipelineCoordinator` → `ReaderViewModel` → `WordMatcherEngine` hattında `isFinal` iletimi ve geçici STT dalgalanmalarında erken sıçrama/yanlış `offTextSpeech` koruması.
- **Uçtan Uca Gecikme Telemetrisi:** `StealthDiagnosticsHUD` üzerinde eşleştirme süresi (`Eşl`) ve ana iş parçacığı UI boru hattı süresi (`UI`) ayrımı.
- **Yeni Birim Testleri ve Kod Kalitesi Dosyaları:** `PartialGuardAndCloudSTTTests.swift`, `.gitignore`, `.swiftlint.yml`, `.swiftformat`, `LICENSE`, `CHANGELOG.md`, `CONTRIBUTING.md`.
- **3 Dilli Dokümantasyon:** Türkçe (`README.md`), İngilizce (`README.en.md`) ve İspanyolca (`README.es.md`) dokümantasyon ve GitHub Wiki.

### Changed
- **Servisler ve API Arayüzü:** `APIsAndDemoSettingsSubpage` yeniden tasarlandı — 3 sütunlu **Bağlantı Durumu** özeti, Keychain korumalı açılır sağlayıcı kartları (**Google Gemini**, **Groq**, **Cloudflare Workers AI**), görsel **Groq → Cloudflare → Gemini** yedekleme zinciri, kompakt kota göstergesi ve katlanabilir **Okuma Simülatörü**.
- **Güvenlik:** Google Cloud STT API anahtarı URL sorgu parametresinden (`?key=`) güvenli HTTP başlığına (`X-Goog-Api-Key`) taşındı.
- **Gizlilik Açıklamaları:** `Info.plist` içindeki `NSSpeechRecognitionUsageDescription` metni tüm cihaz içi ve isteğe bağlı bulut STT sağlayıcılarını yansıtacak şekilde güncellendi.
- **Modüler Mimari:** `SettingsSheet.swift` 5 ayrı modüle ayrıldı; `WordHighlightOverlayView.swift` (`PDFKitContainerView.swift`'ten) ve `LibraryCardComponents.swift` (`LibrarySheet.swift`'ten) çıkarıldı.
- **CI/CD:** `.github/workflows/build-ios.yml` her push/PR'da tüm birim test hedefini (`-only-testing:PDFTakipTests`) çalıştıracak, sabitlenmiş `XcodeGen 2.42.0` kullanacak ve isteğe bağlı SwiftLint denetimi yapacak şekilde güncellendi.
- **Cihaz Test Matrisi:** `DEVICE_TEST_MATRIX.md` minimum sürümü `iOS 18.0+` olarak hizalandı.

## [1.0.0] - 2026-20-12
- İlk sürüm: iOS 18.0+ PDFKit canlı kelime takibi, Apple cihaz içi konuşma tanıma, Deepgram WebSocket akışı, Vision OCR, Picture-in-Picture küçük kartı, sıra/isim uyarıları ve Gemini destekli kelime anlamlandırma.
