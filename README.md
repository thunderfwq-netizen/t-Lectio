<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.png">
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light.png">
    <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src=".github/assets/hero-dark.png" width="100%">
  </picture>
  <p>
    <strong><img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe</strong> &nbsp;·&nbsp;
    <a href="README.en.md"><img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English</a> &nbsp;·&nbsp;
    <a href="README.es.md"><img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español</a>
  </p>
  <p>
    <a href="https://developer.apple.com/ios/"><img src="https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="iOS 18.0+"></a>
    <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-6.1%20%C2%B7%20Xcode%2016.4-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6.1 · Xcode 16.4"></a>
    <a href="https://developer.apple.com/xcode/swiftui/"><img src="https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20Vision%20OCR-1C1C1E?style=for-the-badge&logo=swift&logoColor=white" alt="SwiftUI PDFKit + Vision OCR"></a>
    <a href=".github/workflows/build-ios.yml"><img src="https://img.shields.io/badge/CI-108%20Unit%20%2B%205%20UI%20Tests-10B981?style=for-the-badge&logo=githubactions&logoColor=white" alt="CI Unit + UI Tests"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge" alt="License: MIT"></a>
  </p>
</div>

# t'Lectio

**Konuşulan kelimeleri PDF üzerinde doğru zamanda ve doğru konumda takip edin.**

t'Lectio; ders, seminer ve okuma oturumlarında konuşmacının söylediği kelimeleri iPhone üzerindeki PDF belgenizde gerçek zamanlı olarak vurgulayan açık kaynaklı bir iOS (`Swift` / `SwiftUI`) uygulamasıdır.

## Uygulama Ekran Görüntüleri

<table>
  <tr>
    <td align="center" width="25%"><img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Odak Modu Canlı Takip" width="210"><br><sub><b>Odak Modu · Canlı Takip</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Picture-in-Picture Mini Kart" width="210"><br><sub><b>PiP Mini Kart</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Ses ve Erişilebilirlik Ayarları" width="210"><br><sub><b>Ses &amp; Erişilebilirlik</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="Canlı Telemetri HUD" width="210"><br><sub><b>PDF Okuyucu &amp; Telemetri</b></sub></td>
  </tr>
</table>

## Sistem ve Derleme Gereksinimleri

- **Hedef iOS Sürümü:** `iOS 18.0+` (CI derleme ortamı: `Xcode 16.4`, `Swift 6.1`, `iOS 18.5 SDK`)
- **Apple SpeechAnalyzer (`iOS 26+`):** Kaynak kodda `#if compiler(>=6.2)` koşulu altındadır; yalnızca **Xcode 26+ / Swift 6.2+** ile derlenen sürümlerde etkinleşir. Xcode 16.4 / Swift 6.1 ile üretilen CI IPA sürümlerinde derlenmez; yerine `SFSpeechRecognizer` kullanılır.
- **Proje Üretimi:** `project.yml` üzerinden [XcodeGen](https://github.com/yonaskolb/XcodeGen) ile `.xcodeproj` oluşturulur.

## Konuşma Motorları, Protokoller ve Doğrulama Durumu

| Motor | Protokol / Mimarî | Doğrulama Türü | Not |
| :--- | :--- | :--- | :--- |
| **Apple Speech** | `SFSpeechRecognizer` (Cihaz içi / Apple bulut) | Fiziksel cihaz + Simülatör | Çevrimdışı çalışma; cihaz, dil paketi ve sistem ayarına bağlıdır. |
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (`iOS 26+`) | Sözleşme / Koşullu derleme | `#if compiler(>=6.2)` gerektirir (Xcode 26+). |
| **Deepgram Nova-3 (EU)** | Gerçek zamanlı WebSocket | Birim testi + Canlı API sözleşmesi | `wss://api.eu.deepgram.com`, 16 kHz Linear16 PCM. |
| **AssemblyAI / ElevenLabs / Speechmatics** | Gerçek zamanlı WebSocket | Birim testi + Protokol sözleşmesi | Kesin/ara sonuç davranışı sağlayıcıya göre değişir. |
| **OpenAI Whisper / Groq Whisper** | HTTP Parça Tabanlı (`REST / WAV`) | Birim testi + Sözleşme | Ses parçaları periyodik HTTP istekleriyle gönderilir. |
| **Google Cloud STT / Azure AI Speech** | **HTTP Parça Tabanlı (~2,2 sn · `REST / WAV`)** | Birim testi + Sözleşme | WebSocket streaming değildir; yaklaşık 2,2 sn'lik ses parçalarıyla çalışır. |

## Yapay Zekâ Servisleri ve Gizlilik

- **Kelime Anlamı (`AIWordMeaningService.swift`):** Yalnızca **Google Gemini API** kullanır.
- **Bağlamsal Sıra Uyarısı (`CloudAIClient.swift`):** **Groq**, **Cloudflare Workers AI** ve **Google Gemini** sağlayıcılarını destekler (istek başına en fazla 2 sağlayıcı).
- **Veri Akışı:** PDF metin çıkarma, Vision OCR ve kelime eşleştirme cihaz içinde çalışır. Bulut STT veya yapay zekâ özelliği etkinleştirildiğinde yalnızca ilgili ses parçası veya metin bağlamı seçtiğiniz sağlayıcıya gönderilir; tüm API anahtarları iOS **Keychain**'de saklanır. Ayrıntılar: [PRIVACY.md](PRIVACY.md) · [SECURITY.md](SECURITY.md).

## Performans ve Test Kapsamı

- **Eşleştirme Motoru (`WordMatcherEngine`):** Belirtilen `0.011 ms` (P95: `0.016 ms`) değeri yalnızca bellek içi kelime eşleştiricinin CPU çalışma süresidir; mikrofon girişinden PDF vurgusuna kadar geçen uçtan uca gecikmeyi ifade etmez.
- **Otomatik CI Kapısı (`.github/workflows/build-ios.yml`):** Her PR ve release öncesinde **108 birim testi (`PDFTakipTests`)** ve **5 UI testi (`PDFTakipUITests`)** zorunlu çalışır; test atlayarak sürüm üretilemez. Her release `tLectio.ipa`, `tLectio.ipa.sha256` ve `build-manifest.json` ile yayımlanır.
- **Fiziksel Cihaz Doğrulama Matrisi:** [DEVICE_TEST_MATRIX.md](DEVICE_TEST_MATRIX.md)

## Depo Dosyaları ve Wiki Rehberi

| Kaynak | İçerik |
| :--- | :--- |
| [Wiki Ana Sayfa](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Home) | Tüm rehberlerin merkezi dizini |
| [Sideloadly Hızlı Kurulum](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sideloadly-Hizli-Kurulum) | Unsigned IPA kurulum adımları |
| [Ses Motorları ve Maliyet Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Ses-Motorlari-ve-Maliyet-Analizi) | 9 motor karşılaştırması, protokoller ve kotalar |
| [Performans ve Ölçüm Metodolojisi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Performans-ve-Olcum-Metodolojisi) | CPU, gecikme, pil ve bellek ölçüm sınırları |
| [Güvenlik, Gizlilik ve Test](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Guvenlik-Gizlilik-ve-Test-Mimarisi) | Keychain, ağ akışı ve test mimarisi |
| [Sorun Giderme ve SSS](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sorun-Giderme-ve-SSS) · [SUPPORT.md](SUPPORT.md) | Sık karşılaşılan hatalar ve destek kanalları |
| [CHANGELOG.md](CHANGELOG.md) · [CONTRIBUTING.md](CONTRIBUTING.md) | Sürüm geçmişi ve katkı kuralları |
