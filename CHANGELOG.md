# Changelog

Bu dosya **t'Lectio iOS** projesindeki önemli değişiklikleri [Keep a Changelog](https://keepachangelog.com/tr/1.1.0/) ve [Semantic Versioning](https://semver.org/) biçiminde belgeler.

## [Unreleased]

### Added
- Topluluk, gizlilik ve otomasyon dosyaları: `PRIVACY.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md`, `.github/workflows/docs-check.yml`, `.github/ISSUE_TEMPLATE/` ve `.github/PULL_REQUEST_TEMPLATE.md`.

### Changed
- Üç dilli dokümantasyon (`README.md`, `README.en.md`, `README.es.md`), `CONTRIBUTING.md`, `DEVICE_TEST_MATRIX.md` ve `project.yml` (`MARKETING_VERSION: 1.0.1`) eşitlendi; yinelenen küçük harfli belge kopyaları temizlendi.
- **Etiket Standardı Notu:** `1.0.0` ve `1.0.1` etiketleri `v` öneki olmadan yayımlanmıştır; `.github/workflows/build-ios.yml` (`tags: ['v*']`) ile uyum için sonraki sürümlerde `v1.0.2` biçimi kullanılacaktır.

## [1.0.1] - 2026-12-21 (Ön Sürüm)

### Added
- **Çoklu Bulut STT Sağlayıcıları:** Deepgram Nova-3'e ek olarak 6 bulut konuşma tanıma sağlayıcısı (`Speechmatics`, `AssemblyAI`, `Google Cloud STT`, `Gladia`, `Azure AI Speech`, `ElevenLabs Scribe`), tek motorlu API anahtarı yönetimi ve yerel harcama/kota takipçisi (`CloudSTTUsageStore`).
- **Büyük Salon / Amfi Profili:** Tek dokunuşla açılıp kapandığında önceki tüm ayarları geri yükleyen uzak ses profili.
- **Kısmi (`isFinal`) Transkript Koruması:** Geçici STT dalgalanmalarında erken sıçrama ve yanlış `offTextSpeech` tetiklenmesini engelleyen koruma katmanı.
- **Uçtan Uca Gecikme Telemetrisi:** `StealthDiagnosticsHUD` üzerinde eşleştirme süresi (`Eşl`) ve ana iş parçacığı UI boru hattı süresi (`UI`) ayrımı.
- **15 Birim Test Paketi + UI Testleri:** `PartialGuardAndCloudSTTTests` ve `PDFExtractorTests` eklendi.
- **Fiziksel Cihaz Doğrulaması (iPhone 15 · iOS 27.0):** `DEVICE_TEST_MATRIX.md` üzerinde **18/19 GEÇTİ, 1 KISMI** (25 dk arka plan/PiP, Siri/çağrı/Bluetooth kesintisi, Uçak Modu dönüşü, yerleşik 4'lü benchmark, JSON yedekleme).
- **3 Dilli Dokümantasyon:** Türkçe, İngilizce ve İspanyolca README dosyaları eklendi.

### Changed
- **Servisler ve API Arayüzü:** 3 sütunlu Bağlantı Durumu özeti, Keychain korumalı sağlayıcı kartları (**Google Gemini**, **Groq**, **Cloudflare Workers AI**) ve görsel **Groq → Cloudflare → Gemini** yedekleme zinciri.
- **Modüler Mimari:** `SettingsSheet.swift` 5 ayrı modüle ayrıldı; `WordHighlightOverlayView.swift` ve `LibraryCardComponents.swift` çıkarıldı.
- **CI/CD:** Sabitlenmiş `XcodeGen 2.42.0` ve kod değişikliklerinde (`**.md`, `LICENSE`, `.gitignore` hariç) otomatik `PDFTakipTests` koşusu ile `tLectio.ipa.sha256` paketleme adımı.

### Security
- Google Cloud STT API anahtarı URL sorgu parametresinden (`?key=`) güvenli HTTP başlığına (`X-Goog-Api-Key`) taşındı.
- `Info.plist` içindeki `NSSpeechRecognitionUsageDescription` metni tüm cihaz içi ve isteğe bağlı bulut STT sağlayıcılarını yansıtacak şekilde güncellendi.

## [1.0.0] - 2026-12-20 (Ön Sürüm)

### Added
- İlk sürüm: iOS 18.0+ PDFKit canlı kelime takibi, Apple cihaz içi konuşma tanıma, Deepgram WebSocket akışı, cihaz içi Vision OCR koordinat haritalama, Picture-in-Picture küçük kartı, sıra/isim uyarıları ve Gemini destekli kelime anlamlandırma.

[Unreleased]: https://github.com/thunderfwq-netizen/t-Lectio/compare/1.0.1...HEAD
[1.0.1]: https://github.com/thunderfwq-netizen/t-Lectio/compare/1.0.0...1.0.1
[1.0.0]: https://github.com/thunderfwq-netizen/t-Lectio/releases/tag/1.0.0
