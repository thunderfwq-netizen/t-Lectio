# Changelog

Bu dosya **t'Lectio iOS** projesindeki önemli değişiklikleri [Keep a Changelog](https://keepachangelog.com/tr/1.1.0/) biçimine ve [Semantic Versioning](https://semver.org/lang/tr/) kurallarına uygun olarak belgeler.

## [Unreleased] - 2026-12-21

### Added
- **Çoklu Bulut STT Sağlayıcıları:** Deepgram Nova-3'e ek olarak 6 bulut konuşma tanıma sağlayıcısı (`Speechmatics`, `AssemblyAI`, `Google Cloud STT`, `Gladia`, `Azure AI Speech`, `ElevenLabs Scribe`), tek motorlu API anahtarı yönetimi, resmi konsol kısayolları ve yerel harcama/kota takipçisi (`CloudSTTUsageStore`).
- **Büyük Amfi Modu (900+ Kişi):** Tek dokunuşla açılan ve kapatıldığında önceki tüm ayarları eksiksiz geri yükleyen uzak ses profili.
- **Kısmi (`isFinal`) Transkript Koruması:** `SpeechPipelineCoordinator` → `ReaderViewModel` → `WordMatcherEngine` hattında `isFinal` iletimi ile geçici STT dalgalanmalarında erken sıçrama ve hatalı `offTextSpeech` tetiklenmesine karşı koruma.
- **Uçtan Uca Gecikme Telemetrisi:** `StealthDiagnosticsHUD` üzerinde eşleştirme süresi (`Eşl`) ve ana iş parçacığı arayüz boru hattı süresi (`UI`) ayrımı.
- **Test ve Kod Kalitesi Altyapısı:** `PartialGuardAndCloudSTTTests.swift`, `.gitignore`, `.swiftlint.yml`, `.swiftformat`, `LICENSE`, `CHANGELOG.md` ve `CONTRIBUTING.md`.
- **Üç Dilli Dokümantasyon:** Türkçe (`README.md`), İngilizce (`README.en.md`) ve İspanyolca (`README.es.md`) dokümantasyon ile çok dilli GitHub Wiki.

### Changed
- **Servisler ve API Arayüzü:** `APIsAndDemoSettingsSubpage` yeniden tasarlandı; 3 sütunlu **Bağlantı Durumu** özeti, Keychain korumalı açılır sağlayıcı kartları (**Google Gemini**, **Groq**, **Cloudflare Workers AI**), görsel **Groq → Cloudflare → Gemini** yedekleme zinciri, kompakt kota göstergesi ve katlanabilir **Okuma Simülatörü** eklendi.
- **Gizlilik Açıklamaları:** `Info.plist` içindeki `NSSpeechRecognitionUsageDescription` metni tüm cihaz içi ve isteğe bağlı bulut STT sağlayıcılarını kapsayacak şekilde güncellendi.
- **Modüler Mimari:** `SettingsSheet.swift` 5 ayrı modüle ayrıldı; `WordHighlightOverlayView.swift` (`PDFKitContainerView.swift` içinden) ve `LibraryCardComponents.swift` (`LibrarySheet.swift` içinden) ayrı dosyalara taşındı.
- **CI/CD Hattı:** `.github/workflows/build-ios.yml` her push ve pull request'te tüm birim test hedefini (`-only-testing:PDFTakipTests`) çalıştıracak, sabitlenmiş `XcodeGen 2.42.0` sürümünü kullanacak ve isteğe bağlı SwiftLint denetimi yapacak şekilde güncellendi.
- **Cihaz Test Matrisi:** `DEVICE_TEST_MATRIX.md` minimum hedef sürümü `iOS 18.0+` ile hizalandı.

### Security
- **Google Cloud STT Kimlik Doğrulaması:** API anahtarı URL sorgu parametresinden (`?key=`) güvenli HTTP başlığına (`X-Goog-Api-Key`) taşındı.

## [1.0.0] - 2026-12-20

### Added
- **İlk Sürüm:** iOS 18.0+ için `PDFKit` canlı kelime takibi, Apple cihaz içi konuşma tanıma, Deepgram WebSocket akışı, cihaz içi Vision OCR, Picture-in-Picture (PiP) küçük kartı, sıra/isim uyarıları ve Gemini destekli kelime anlamlandırma.

[Unreleased]: https://github.com/thunderfwq-netizen/t-Lectio/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/thunderfwq-netizen/t-Lectio/releases/tag/v1.0.0
