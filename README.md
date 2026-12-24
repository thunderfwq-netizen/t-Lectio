<div align="center">
  <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src=".github/assets/hero-dark.png" width="100%">

  <p>**<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe** &nbsp;·&nbsp; [<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](README.en.md) &nbsp;·&nbsp; [<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](README.es.md)</p>

  <p>
[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-6.1%20%C2%B7%20Xcode%2016.4-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20Vision%20OCR-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![CI](https://img.shields.io/badge/CI-Unit%20%2B%20UI%20Tests-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)
  </p>
</div>

# t'Lectio

**Konuşulan kelimeleri PDF üzerinde doğru zamanda ve doğru konumda takip edin.**

t'Lectio; ders, seminer ve okuma oturumlarında konuşmacının söylediği kelimeleri iPhone üzerindeki PDF belgenizde gerçek zamanlı olarak vurgulayan açık kaynaklı bir iOS (Swift / SwiftUI) uygulamasıdır.



## Uygulama Ekran Görüntüleri

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/01_Canli_PDF_Takibi.webp" alt="Canlı PDF Takibi" width="200"><br><sub><b>Canlı PDF Takibi</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/02_Odak_Modu_OLED.webp" alt="Odak Modu (OLED)" width="200"><br><sub><b>Odak Modu (OLED)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/03_Odak_Modu_Sepya.webp" alt="Odak Modu (Sepya)" width="200"><br><sub><b>Odak Modu (Sepya)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/04_Yapay_Zeka_Sozluk.webp" alt="Yapay Zekâ Sözlük" width="200"><br><sub><b>Yapay Zekâ Sözlük</b></sub></td>
  </tr>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/05_PiP_3_Tema.webp" alt="PiP Mini Kart (3 Tema)" width="200"><br><sub><b>PiP Mini Kart (3 Tema)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/06_Akilli_Kutuphane.webp" alt="Akıllı Kütüphane" width="200"><br><sub><b>Akıllı Kütüphane</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/07_Kelime_Atlama.webp" alt="Anlık Kelime Atlama" width="200"><br><sub><b>Anlık Kelime Atlama</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/08_Buyuk_Amfi_Ayarlar.webp" alt="Büyük Amfi & Ayarlar" width="200"><br><sub><b>Büyük Amfi & Ayarlar</b></sub></td>
  </tr>
</table>

## Sistem ve Derleme Gereksinimleri
- **Hedef iOS Sürümü:** `iOS 18.0+` (CI derlemeleri: `iOS 18.5 SDK`, `Xcode 16.4`, `Swift 6.1`)
- **SpeechAnalyzer Desteği (`iOS 26+`):** Kaynak kodda `#if compiler(>=6.2)` koşulu altındadır; yalnızca **Xcode 26+ / Swift 6.2+** ile derlenen sürümlerde etkinleşir. Xcode 16.4 / Swift 6.1 CI IPA sürümlerinde derlenmez.

## Konuşma Motorları, Protokoller ve Doğrulama Durumu
| Motor | Protokol / Mimarî | Doğrulama Türü | Not |
| :--- | :--- | :--- | :--- |
| **Apple Speech** | `SFSpeechRecognizer` (Yerel / Apple) | Fiziksel Cihaz (Canlı) | Desteklenen cihaz ve indirili dil paketlerinde çevrimdışı çalışabilir; cihaz/dile göre ağ gerekebilir. |
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (iOS 26+) | Yalnızca Xcode 26+ / Swift 6.2+ | Xcode 16.4 CI paketlerinde derlenmez. |
| **Deepgram Nova-3** | WebSocket (WSS · Streaming) | Fiziksel Cihaz (Canlı) | Kullanıcı API anahtarı gerekir. |
| **ElevenLabs Scribe** | WebSocket (WSS · Streaming) | Sözleşme / API + Kısmi Canlı | `commit: false` segment sonlandırma ve yeniden bağlanma testi ayrı takip edilir. |
| **AssemblyAI / Speechmatics / Gladia** | WebSocket (WSS · Streaming) | Sözleşme / API Metadata | Sağlayıcı bazlı canlı uzun oturum testi ayrı raporlanır. |
| **Google Cloud STT** | **HTTP Parça (~2,2 sn · REST)** | Kısmi (Faturalı hesap gerektirir; 403 yedekleme doğrulandı) | Sürekli WebSocket streaming değildir. |
| **Azure AI Speech** | **HTTP Parça (~2,2 sn · WAV)** | Sözleşme / API Metadata | Sürekli WebSocket streaming değildir. |

## Yapay Zekâ Servisleri ve Gizlilik
t'Lectio'nun kendi ara sunucusu yoktur; API anahtarları cihaz içinde **iOS Keychain**'de saklanır ve JSON yedeklerine yazılmaz.
1. **Yapay Zekâ Kelime Anlamı (`AIWordMeaningService.swift`):** Yalnızca **Google Gemini API** kullanır (dokunulan kelime + kısa cümle bağlamı). Anahtar yoksa yerleşik iOS sözlüğü çevrimdışı çalışır.
2. **Bağlamsal Sıra / İsim Uyarısı (`CloudAIClient.swift`):** **Groq, Cloudflare Workers AI ve Gemini** sağlayıcılarını yönetir; **istek başına en fazla 2 sağlayıcı** dener.

## Performans ve Test Kapsamı
- **`0.011 ms` (P95: `0.016 ms`):** Yalnızca bellek içi `WordMatcherEngine` CPU süresidir; mikrofon girişinden PDF vurgusuna **uçtan uca gecikme değildir**.
- **CI Kapısı:** Her PR ve sürüm öncesi `PDFTakipTests` (birim) ve `PDFTakipUITests` (arayüz) testlerinin birlikte geçmesi zorunludur; her IPA `tLectio.ipa.sha256` ve `build-manifest.json` ile yayımlanır.

## Destek ve Wiki
- Kullanıcı sorun giderme rehberi: [`SUPPORT.md`](SUPPORT.md)
- Teknik referans sayfaları: `wiki/Speech-Engines-and-Protocols.md`, `wiki/AI-Services-and-Privacy.md`, `wiki/Performance-and-Verification.md`