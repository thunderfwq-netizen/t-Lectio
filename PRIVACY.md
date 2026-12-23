# Gizlilik Politikası ve Veri Akışı (PRIVACY.md)

Son güncelleme: 23 Aralık 2026

Bu belge, **t'Lectio (iOS — `com.tlectio.app`)** uygulamasının mikrofon sesi, PDF belgeleri, API anahtarları ve yedekleme dosyaları üzerindeki veri akışını şeffaf biçimde açıklar.

## 1. Cihazda Kalan Veriler (Sunucuya Gönderilmez)

- **PDF Belgeleri ve Kütüphane:** İçe aktarılan tüm PDF dosyaları, okuma ilerlemesi, yer imleri, oturum geçmişi ve Kelime Defteri yalnızca cihaz içinde (`Application Support` / `UserDefaults`) tutulur.
- **Vision OCR:** Taranmış PDF'lerin metin ve koordinat çıkarımı tamamen cihaz içi Apple Vision çerçevesiyle yapılır; PDF sayfaları veya görselleri hiçbir sunucuya gönderilmez.
- **Apple Yeni Nesil (`SpeechAnalyzer`) ve Yerleşik Sözlük:** Tamamen çevrimdışı çalışır.
- **Apple Klasik (`SFSpeechRecognizer`):** Cihaz ve seçili dil yerel tanımayı destekliyorsa (`preferOnDevice && supportsOnDeviceRecognition`) ses cihazda işlenir; desteklemiyorsa iOS sistem konuşma servisi Apple Bulut'u kullanabilir.

## 2. Mikrofon Sesi Hangi Durumlarda Cihazdan Çıkar?

Varsayılan modda (cihaz içi Apple tanıma) mikrofon sesi üçüncü taraf sunuculara gönderilmez. Yalnızca kullanıcı **Ayarlar → Servisler ve API** üzerinden isteğe bağlı bir bulut konuşma tanıma (STT) motoru seçip kendi API anahtarını girdiğinde canlı ses akışı doğrudan seçili sağlayıcıya iletilir:

| Sağlayıcı | İletilen Veri | Kimlik Doğrulama | Gizlilik Politikası |
| :--- | :--- | :--- | :--- |
| **Deepgram Nova-3** | Canlı PCM ses akışı (WebSocket) | HTTP/WS Başlığı (`Authorization`) | https://deepgram.com/privacy |
| **Speechmatics** | Canlı ses akışı (AB WebSocket) | HTTP/WS Başlığı (`Authorization`) | https://www.speechmatics.com/privacy |
| **AssemblyAI** | Canlı ses akışı (WebSocket) | HTTP/WS Başlığı (`Authorization`) | https://www.assemblyai.com/legal/privacy-policy |
| **Google Cloud STT** | Canlı ses akışı (HTTPS/gRPC) | HTTP Başlığı (`X-Goog-Api-Key`) | https://cloud.google.com/terms/cloud-privacy-notice |
| **Gladia** | Canlı ses akışı (AB WebSocket) | HTTP/WS Başlığı (`x-gladia-key`) | https://www.gladia.io/privacy-policy |
| **Azure AI Speech** | Canlı ses akışı (Seçili bölge) | HTTP Başlığı (`Ocp-Apim-Subscription-Key`) | https://privacy.microsoft.com/ |
| **ElevenLabs Scribe** | Canlı ses akışı (WebSocket) | HTTP Başlığı (`xi-api-key`) | https://elevenlabs.io/privacy-policy |

t'Lectio'nun kendi ara sunucusu yoktur; ses akışı doğrudan cihazdan kullanıcının seçtiği sağlayıcıya gider ve ilgili sağlayıcının kendi veri saklama/işleme koşullarına tabidir.

## 3. Yapay Zekâ Özellikleri (Gemini, Groq, Cloudflare Workers AI)

- **Gönderilen Veri:** PDF'nin tamamı hiçbir zaman gönderilmez. Yalnızca kullanıcı kelime açıklaması veya sıra/isim bağlamı özelliğini etkinleştirdiğinde ilgili kelime ve yakın cümle bağlamı seçili sağlayıcıya iletilir.
- **Sağlayıcı Politikaları:** [Google Gemini](https://ai.google.dev/gemini-api/terms), [Groq](https://groq.com/privacy-policy/), [Cloudflare](https://www.cloudflare.com/privacypolicy/).

## 4. API Anahtarları ve JSON Yedekleme

- **Depolama:** Tüm API anahtarları şifreli **iOS Keychain** içinde `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` ve `kSecAttrSynchronizable = false` bayraklarıyla saklanır (iCloud Keychain'e eşitlenmez).
- **JSON Yedekleme (`tLectio_Yedek.json`):** Uygulama ayarlarını, okuma ilerlemesini, oturum özetlerini ve Kelime Defteri kayıtlarını içerir; **API anahtarlarını ve ham PDF dosyalarını içermez**.

## 5. Verilerinizi Nasıl Silebilirsiniz?

- **Tekil PDF veya Kelime Silme:** Uygulama içinden belgeyi/kelimeyi sildiğinizde ilgili yerel önbellek ve OCR koordinatları temizlenir.
- **API Anahtarlarını Silme:** **Ayarlar → Servisler ve API** üzerinden ilgili sağlayıcı anahtarını silebilirsiniz.
- **Tüm Verileri Silme:** Uygulamayı iPhone'dan kaldırdığınızda tüm yerel veriler ve cihaz içi Keychain kayıtları silinir.

## 6. Apple Gizlilik Manifesti

Uygulama `PDFTakip/Resources/PrivacyInfo.xcprivacy` dosyasını içerir; reklam kimliği (IDFA), üçüncü taraf izleyici SDK veya analitik kütüphanesi barındırmaz.
