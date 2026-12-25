# Gizlilik Politikası ve Veri Akışı (PRIVACY.md)

Son güncelleme: 23 Aralık 2026

Bu belge, **t'Lectio (iOS — `com.tlectio.app`)** uygulamasının mikrofon sesi, PDF belgeleri, yapay zekâ istekleri, API anahtarları ve JSON yedekleme dosyaları üzerindeki veri akışını doğrudan uygulama kaynak koduna dayanarak şeffaf biçimde açıklar.

> **Kısa Özet:** t'Lectio'nun kendi ara sunucusu, kullanıcı hesabı, reklam kimliği (IDFA) veya üçüncü taraf izleyici SDK'sı yoktur. PDF belgeleri ve Vision OCR cihaz içinde işlenir; harici sunuculara yalnızca kullanıcının açıkça seçtiği ve kendi API anahtarını girdiği bulut STT veya yapay zekâ servisleri üzerinden veri iletilir.

---

## 1. Cihazda Kalan Veriler

- **PDF Belgeleri ve Kütüphane:** İçe aktarılan PDF dosyaları, okuma ilerlemesi, oturum geçmişi ve Kelime Defteri yalnızca cihaz içinde (`Application Support` ve `UserDefaults`) saklanır.
- **Vision OCR (`VisionOCRService.swift`):** Metin katmanı olmayan taranmış PDF sayfaları cihaz içi Apple Vision çerçevesiyle işlenir. Geçici kelime ve koordinat haritası canlı vurgulama için kullanılır; orijinal PDF dosyası değiştirilmez, kalıcı metin katmanı yazılmaz ve PDF sayfaları hiçbir sunucuya gönderilmez.
- **Yerleşik iOS Sözlüğü:** Uygulama içi `Sözlükte Ara` işlemi iOS'un yerleşik sistem sözlüğünü kullanır; harici bir API çağrısı yapmaz.
- **AI Kelime Açıklaması Önbelleği (`AIWordMeaningService.swift`):** Daha önce Gemini'den alınan kelime açıklamaları en fazla 500 kayıtla sınırlı olarak cihazın `Caches/ai_word_cache.json` dosyasında `.completeFileProtectionUntilFirstUserAuthentication` koruması ve `isExcludedFromBackup = true` bayrağıyla tutulur (iCloud yedeğine dahil edilmez).

---

## 2. Apple Konuşma Tanıma Motorları (Çevrimdışı ve Bulut Ayrımı)

t'Lectio iki farklı Apple konuşma tanıma motoru sunar. **Her iki motor da koşulsuz olarak çevrimdışı değildir**; çalışma koşulları aşağıda ayrılmıştır:

| Motor | Kaynak Sınıfı | Model / İnternet Gereksinimi | Veri Akışı |
| :--- | :--- | :--- | :--- |
| **Apple Yeni Nesil (`SpeechAnalyzer`, iOS 26+)** | `SpeechAnalyzerService.swift` | Seçili dil modeli cihazda yoksa uygulama `AssetInventory.assetInstallationRequest` üzerinden Apple'dan dil modelini indirir ve kurar. | Dil modeli cihaza kurulduktan sonra canlı konuşma tanıma **tamamen cihaz içinde ve çevrimdışı** çalışır. |
| **Apple Klasik (`SFSpeechRecognizer`)** | `SpeechRecognizerService.swift` | `preferOnDeviceRecognition` açık **ve** cihaz/dil yerel tanımayı destekliyorsa (`supportsOnDeviceRecognition == true`) `requiresOnDeviceRecognition = true` atanır. | Yerel tanıma desteği yoksa `requiresOnDeviceRecognition = false` olur ve iOS sistem konuşma servisi sesi **Apple Bulut** sunucularına gönderebilir. Uzun oturumlarda 45 saniyelik oturum rotasyonu uygulanır. |

---

## 3. İsteğe Bağlı Bulut STT Sağlayıcıları (7 Motor)

Varsayılan Apple motorları kullanıldığında mikrofon sesi hiçbir üçüncü taraf STT sağlayıcısına gönderilmez. Yalnızca kullanıcı **Ayarlar → Servisler ve API** üzerinden bir bulut STT motoru seçip kendi API anahtarını kaydettiğinde ve canlı dinlemeyi başlattığında mikrofon sesi doğrudan seçili sağlayıcıya iletilir.

| Sağlayıcı | Gönderilen Veri | Bağlantı Biçimi ve Uç Nokta | Kimlik Doğrulama Başlığı | Tetiklenme Koşulu | Gizlilik Politikası |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Deepgram Nova-3** | Canlı PCM ses akışı (16 kHz) + isteğe bağlı anahtar kelimeler (`keyterm`) | WebSocket (`wss://<euHost>/v1/listen`) ve REST doğrulama (`https://<euHost>/v1/listen`) | `Authorization: Token <apiKey>` | Kullanıcı Deepgram seçip anahtar girerek dinlemeyi başlattığında | https://deepgram.com/privacy |
| **Speechmatics** | Canlı PCM ses akışı | AB WebSocket (`wss://eu2.rt.speechmatics.com/v2`) | `Authorization: Bearer <apiKey>` | Kullanıcı Speechmatics seçip anahtar girerek dinlemeyi başlattığında | https://www.speechmatics.com/privacy |
| **AssemblyAI** | Canlı 16 kHz `pcm_s16le` ses akışı | WebSocket (`wss://streaming.assemblyai.com/v3/ws`) | `Authorization: <apiKey>` | Kullanıcı AssemblyAI seçip anahtar girerek dinlemeyi başlattığında | https://www.assemblyai.com/legal/privacy-policy |
| **Google Cloud STT** | Parçalı (chunked) canlı ses verisi | HTTPS REST (`https://speech.googleapis.com/v1/speech:recognize`) | `X-Goog-Api-Key: <apiKey>` (URL sorgu parametresi kullanılmaz) | Kullanıcı Google Cloud STT seçip anahtar girerek dinlemeyi başlattığında | https://cloud.google.com/terms/cloud-privacy-notice |
| **Gladia** | Oturum başlatma + canlı ses akışı | HTTPS oturum (`https://api.gladia.io/v2/live`) ardından canlı V2 WebSocket | `x-gladia-key: <apiKey>` | Kullanıcı Gladia seçip anahtar girerek dinlemeyi başlattığında | https://www.gladia.io/privacy-policy |
| **Azure AI Speech** | Parçalı canlı ses verisi | Bölge seçmeli HTTPS REST (`https://<region>.stt.speech.microsoft.com/...`) | `Ocp-Apim-Subscription-Key: <apiKey>` | Kullanıcı Azure AI Speech seçip anahtar ve bölge girerek dinlemeyi başlattığında | https://privacy.microsoft.com/ |
| **ElevenLabs Scribe** | Canlı ses akışı (ve isteğe bağlı bakiye sorgusu) | WebSocket (`wss://api.elevenlabs.io/v1/speech-to-text/realtime`) | `xi-api-key: <apiKey>` | Kullanıcı ElevenLabs seçip anahtar girerek dinlemeyi veya kredi sorgusunu başlattığında | https://elevenlabs.io/privacy-policy |

t'Lectio'nun kendi ara sunucusu yoktur; ses akışı doğrudan cihazdan seçili sağlayıcıya gider ve o sağlayıcının veri saklama/işleme koşullarına tabidir.

---

## 4. İsteğe Bağlı Yapay Zekâ Servisleri (Gemini, Groq, Cloudflare Workers AI)

**PDF belgesinin tamamı hiçbir koşulda hiçbir yapay zekâ sağlayıcısına gönderilmez.**

| Özellik | Sağlayıcılar ve Uç Nokta | Gönderilen Veri | Kimlik Doğrulama | Tetiklenme Koşulu |
| :--- | :--- | :--- | :--- | :--- |
| **Kelime Anlamı (`AIWordMeaningService.swift`)** | **Google Gemini** (`https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent`) | Yalnızca seçilen **kelime** ve geçtiği **tek cümle bağlamı** | `x-goog-api-key: <apiKey>` | Kullanıcı bir kelimeye dokunup **Yapay Zekâ ile Açıkla** seçeneğini tetiklediğinde |
| **Sınıf İçi Sıra/Çağrı Uyarısı (`CloudAIClient.swift`)** | **Groq** (`https://api.groq.com/openai/v1/chat/completions`), **Cloudflare Workers AI** (`https://api.cloudflare.com/client/v4/accounts/<accountID>/ai/v1/chat/completions`), **Google Gemini** (`...:generateContent`) | Yalnızca son konuşma transkripti (en fazla **360 karakter**), aktif konum civarındaki kısa PDF parçası (en fazla **420 karakter**) ve kullanıcının tanımladığı öğrenci/tetik kelimeleri | Groq & Cloudflare: `Authorization: Bearer <token>`, Gemini: `x-goog-api-key: <apiKey>` | Kullanıcı sıra uyarısı AI desteğini etkinleştirip ilgili sağlayıcı anahtarlarını kaydettiğinde |

- `CloudAIClient`, disk önbelleği ve çerez tutmayan izole `.ephemeral` `URLSession` kullanır; `OSLog` kayıtlarına konuşma transkripti veya API anahtarı yazmaz.
- Sağlayıcı politikaları: [Google Gemini API Şartları](https://ai.google.dev/gemini-api/terms) · [Groq Gizlilik Politikası](https://groq.com/privacy-policy/) · [Cloudflare Gizlilik Politikası](https://www.cloudflare.com/privacypolicy/).

---

## 5. iOS Keychain ve API Anahtarı Güvenliği (`KeychainHelper.swift`)

- **Depolama Politikası:** Tüm bulut STT API anahtarları, Gemini anahtarı, Groq anahtarı, Cloudflare API belirteci ve Cloudflare Hesap Kimliği yalnızca cihaz içi şifreli **iOS Keychain** (`service: com.tlectio.app.secrets`) içinde şu bayraklarla saklanır:
  - `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`: Arka plan ses / PiP yeniden bağlantılarının kilitli ekranda kesilmemesi için ilk kilit açılışından sonra yalnızca bu cihazda erişilebilir; iCloud veya bilgisayar yedeklerine aktarılmaz.
  - `kSecAttrSynchronizable = false`: iCloud Keychain ile diğer cihazlara eşitlenmez.
- **Azure Bölge Adı İstisnası:** Gizli anahtar niteliği taşımayan Azure bölge kodu (ör. `westeurope`) `UserDefaults` (`tlectio.azureSpeech.region`) içinde tutulur; Azure abonelik anahtarı ise Keychain'de saklanır.
- **Önemli iOS Keychain Uyarısı (Uygulama Kaldırma Davranışı):** iOS işletim sistemi, bir uygulama cihazdan kaldırıldığında Keychain kayıtlarının otomatik olarak silineceğini **garanti etmez**. Uygulama silinip yeniden kurulduğunda önceki Keychain kayıtları cihazda kalmaya devam edebilir. API anahtarlarınızı kesin olarak temizlemek için uygulamayı kaldırmadan önce **Ayarlar → Servisler ve API** ekranından her kayıtlı anahtarın yanındaki **Anahtarı Sil** (`deleteAPIKey` / `deleteGeminiKey` / `deleteGroqKey` / `deleteCloudflareCredentials`) işlemini uygulamanız gerekir.

---

## 6. JSON Yedekleme (`tLectio_Yedek.json`)

**Ayarlar → Veri ve Yedekleme → Tüm Verileri Yedekle** ile oluşturulan JSON dosyası (`AppBackupPayload`, içe aktarma üst sınırı 25 MB) yalnızca şu alanları içerir:

- **İçerir:** Şema sürümü (`version`), dışa aktarma tarihi (`exportedAt`), uygulama ayarları (`settings` — tanımlıysa öğrenci/tetik kelimeleri dahil), belge bazlı okuma ilerlemesi (`progressMap`), Kelime Defteri kayıtları (`vocabulary`), okuma oturumu geçmişi (`history`) ve yerel öğrenme istatistikleri (`learningTelemetry`).
- **İçermez:** API anahtarları (Keychain'de kalır), ham PDF dosyaları ve ses kayıtları.

> **Paylaşım Uyarısı:** `tLectio_Yedek.json` dosyası okuma geçmişinizi, dosya adlarınızı ve tanımladıysanız öğrenci/tetik kelimelerinizi içerir. Bu dosyayı herkese açık alanlarda paylaşmayın.

---

## 7. Verilerinizi Nasıl Silebilirsiniz?

Farklı veri türleri farklı depolama katmanlarında tutulduğu için silme adımları ayrılmıştır:

1. **API Anahtarlarını Silme (Keychain):** **Ayarlar → Servisler ve API** ekranında ilgili STT veya AI sağlayıcı kartını açıp **Anahtarı Sil** düğmesine dokunun. Uygulamayı kaldırmadan önce bu adımı tamamlamanız önerilir.
2. **Tekil PDF Belgesi veya Kelime Defteri Kaydı Silme:** Kütüphane listesinden PDF'yi sildiğinizde ilgili kopya ve yerel önbellek temizlenir; Kelime Defteri'nden tekil kayıtları kaydırarak silebilirsiniz.
3. **Okuma Geçmişini Temizleme:** İstatistik / geçmiş ekranından okuma geçmişini temizleyebilirsiniz (`clearReadingHistory`).
4. **Yerel Uygulama Verilerini Kaldırma:** Uygulamayı iPhone'dan kaldırdığınızda uygulama kapsayıcısındaki PDF kopyaları, ayarlar, geçmiş, Kelime Defteri ve `Caches/ai_word_cache.json` önbelleği silinir; ancak iOS davranışı gereği Keychain kayıtları kalabileceğinden anahtarları önceden uygulama içinden silin.

---

## 8. Apple Gizlilik Manifesti

Uygulama `PDFTakip/Resources/PrivacyInfo.xcprivacy` dosyasını içerir. Reklam kimliği (IDFA), çapraz uygulama izleme veya üçüncü taraf analitik SDK'sı barındırmaz. Güvenlik açığı bildirimleri için [`SECURITY.md`](../SECURITY.md) belgesine başvurun.
