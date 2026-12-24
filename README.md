# t'Lectio

**Konuşulan kelimeleri PDF üzerinde doğru zamanda ve doğru konumda takip edin.**

t'Lectio; ders, seminer ve okuma oturumlarında konuşmacının söylediği kelimeleri iPhone üzerindeki PDF belgenizde gerçek zamanlı olarak vurgulayan açık kaynaklı bir iOS (Swift / SwiftUI) uygulamasıdır.

> **Diller:** Türkçe (`README.md`) · [English](README.en.md) · [Español](README.es.md)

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
