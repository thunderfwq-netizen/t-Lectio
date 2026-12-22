<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light.png">
  <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src=".github/assets/hero-dark.png" width="100%">
</picture>

<br/>
<br/>

**<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe** &nbsp;·&nbsp; **[<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](README.en.md)** &nbsp;·&nbsp; **[<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](README.es.md)**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Bulut%20Motoru-0EA5E9?style=for-the-badge)](#karsilastirma)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Özellikler](#ozellikler)** &nbsp;·&nbsp;
**[Nasıl Çalışır?](#mimari)** &nbsp;·&nbsp;
**[Motor & Profiller](#karsilastirma)** &nbsp;·&nbsp;
**[Kurulum](#kurulum)** &nbsp;·&nbsp;
**[Testler](#testler)** &nbsp;·&nbsp;
**[Gizlilik](#gizlilik)**

</div>

---

> [!TIP]
> **Sıfır kurulumla çevrimdışı başla:** `t'Lectio`, Apple Cihaz İçi Ses Tanıma ve yerleşik iOS sözlüğü sayesinde hiçbir API anahtarı olmadan doğrudan çalışır. Bulut hassasiyeti veya yapay zekâ kelime açıklaması istediğinde seçtiğin motorun anahtarını uygulama içinden tek dokunuşla güvenle ekleyebilirsin.


> **Arayüz ve Konuşma Dili:** Uygulama arayüzü şu an **Türkçe** olarak sunulmaktadır; canlı konuşma tanıma ve PDF kelime takibi ise **7 dili** (TR, EN, DE, FR, ES, IT, AR) destekler.

## 🎯 Neden t'Lectio?

Derslerde, 900+ kişilik amfilerde, seminerlerde veya uzun PDF okumalarında konuşmacıyı yakalamak, gözünü metinden ayırdığında kaldığın satırı tekrar bulmak ve sıran geldiğinde kaçırmamak için tasarlandı:

- **Düşük gecikmeli görsel takip:** `PDFKit` üzerinde sıfır annotation yüküyle çalışan özel `CALayer` vurgu katmanı ve 3 saniyelik manuel kaydırma koruması.
- **Metin dışı konuşmaya dayanıklı:** Konuşmacı PDF dışına çıkıp açıklama yaptığında takibi bozmaz, bekler ve metne döndüğünde otomatik kilitlenir.
- **Büyük Amfi Modu (900+ Kişi):** Tek anahtarla açılıp kapanabilen özel mod; uzak ses, yankı bastırma, geniş fonetik kurtarma ve 4 darbeli güçlü tetik uyarısını devreye alır, kapatınca kişisel ayarlarını geri yükler.
- **Taranmış PDF'lerde bile tam destek:** Metin katmanı olmayan belgeleri termal ve pil durumuna duyarlı **Vision OCR** motoruyla anında aranabilir hale getirir.
- **Başka uygulamadayken bile seninle:** Arka planda yüzen **Küçük Kart (PiP)** ile akışı gör, adın veya tetik kelimen duyulduğunda titreşim ve bildirimle tek dokunuşta metne dön.

---

<a id="ozellikler"></a>
## ✨ Öne Çıkan Özellikler

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Gerçek Zamanlı PDF Takibi</h3>
      Konuşulan kelimeyi PDF sayfasında anlık vurgular, sayfayı akıcı şekilde aşağı kaydırır ve satır/bölge yakınlaştırmasıyla göz yorgunluğunu azaltır.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 Ses Motoru &amp; Harcama Limiti</h3>
      <b>Apple (Cihaz İçi)</b> ile <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure ve ElevenLabs</b> arasında geçiş; seçili motora özel anahtar ekranı ve canlı kota/harcama takibi.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Büyük Amfi Modu (900+ Kişi)</h3>
      Diğer ayarlarından bağımsız özel mod: yüksek tavanlı, yankılı salonlar için uzak ses profili, 10 saniyelik tetik tamponu ve kapatınca eski ayarlara otomatik dönüş.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Akıllı Sıra Uyarısı</h3>
      Adın veya belirlediğin tetik kelimeler hem PDF metninde hem de PDF dışı konuşmalarda duyulduğunda anlık titreşim, bildirim ve isteğe bağlı Gemini bağlam desteği verir.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Özelleştirilebilir Tolerans</h3>
      Harf karışıklığı, fonetik telaffuz desteği, kelime atlama koruması, <b>Eşleşme Eşiği</b> ve <b>PDF Dışı Konuşma Gecikmesi</b> çubuklarıyla her konuşmacıya uyum sağlar.
    </td>
    <td width="50%" valign="top">
      <h3>✨ Yapay Zekâ Kelime Anlamı</h3>
      Dokunulan kelimenin cümle bağlamına göre anlamını, kullanımını ve eş anlamlılarını kartta sunar; tek dokunuşla <b>Kelime Defteri</b>ne kaydeder.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Odak Modu &amp; Tema Stüdyosu</h3>
      Dikkat dağıtmayan tipografi odaklı okuma akışı, görsel önizlemeli <b>Açık / Sepya / Koyu</b> okuma ve kütüphane temaları ile yerleşik <b>Kullanım Rehberi</b>.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence &amp; Yedekleme</h3>
      Okuma hızı (WPM), oturum güven oranı, atlanan kelimeler, kalıcı okuma geçmişi ve tüm veriler için tek dosyalık <b>JSON yedekleme / geri yükleme</b>.
    </td>
  </tr>
</table>

---

<a id="mimari"></a>
## 🧭 Sistem Mimarisi

```mermaid
flowchart LR
    A["🎙️ Mikrofon / Sınıf & Amfi Sesi"] --> B["ClassroomAudioProcessor<br/>Kazanç & Gürültü Bastırma"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>Cihaz İçi"]
    C --> D2["Deepgram & 6 Bulut STT<br/>Canlı Akış + Kota Takibi"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Otomatik Kaydırma & Zoom"]
    E --> G["🔔 Sıra Uyarısı<br/>Titreşim + Bildirim"]
    E --> H["🪟 Küçük Kart & Odak Modu"]

    style A fill:#0f172a,stroke:#38bdf8,color:#f8fafc
    style B fill:#1e293b,stroke:#64748b,color:#f8fafc
    style C fill:#1e293b,stroke:#6366f1,color:#f8fafc
    style D1 fill:#0c4a6e,stroke:#38bdf8,color:#e0f2fe
    style D2 fill:#312e81,stroke:#818cf8,color:#e0e7ff
    style E fill:#1e293b,stroke:#f59e0b,color:#fef3c7
    style F fill:#064e3b,stroke:#34d399,color:#d1fae5
    style G fill:#7c2d12,stroke:#fb923c,color:#ffedd5
    style H fill:#1e1b4b,stroke:#a78bfa,color:#ede9fe
```

---

<a id="karsilastirma"></a>
## ⚙️ Ses Motorları ve Tolerans Profilleri

| Ses Motoru | Çalışma Biçimi | Ücretsiz Kota / Kredi | Öne Çıkan Avantaj |
| :--- | :--- | :--- | :--- |
| **Apple Yeni Nesil / Klasik** | Cihaz içi (Çevrimdışı) | Sınırsız ücretsiz | Sıfır API kurulumu, maksimum gizlilik |
| **Deepgram Nova-3 (Pro)** | Gerçek zamanlı WebSocket | $200 tek seferlik kredi (~690 saat) | Çok düşük gecikme, anahtar kelime (keyterm) desteği |
| **Speechmatics (Linden/Melia)** | Gerçek zamanlı WebSocket (AB) | $100 tek seferlik kredi (~330–500 saat) | Güçlü aksan ve gürültülü ortam doğruluğu |
| **AssemblyAI (3.7 Realtime)** | Gerçek zamanlı WebSocket | $50 tek seferlik kredi (~166 saat) | Kredi kartı istemeden hızlı kurulum |
| **Google Cloud STT** | Canlı ses akışı | Aylık 60 dk + yeni hesap $300 (~312 saat) | Geniş dil ve Google Cloud entegrasyonu |
| **Gladia (AB Sunucu)** | Canlı V2 WebSocket (AB) | €50 ücretsiz kredi (~73–130 saat) | Avrupa sunucusu ve akıcı çoklu dil desteği |
| **Azure AI Speech** | Canlı ses akışı (Bölge seçmeli) | Aylık 5 saat ücretsiz (F0 planı) | Her ay yenilenen ücretsiz kota |
| **ElevenLabs Scribe** | Gerçek zamanlı WebSocket | Aylık 10.000 kredi (~25–30 dk/ay) | Uygulama içinden tek dokunuşla canlı kredi sorgulama |

<details>
<summary><b>🎚️ Telaffuz ve Tolerans Profillerini Görüntüle</b></summary>
<br/>

| Profil | Eşleşme Eşiği | Kelime Atlama | Kimler İçin? |
| :--- | :---: | :---: | :--- |
| **Standart** | Dengeli (~%80) | Tek kelime koruma | Net ve akıcı okuma ortamları |
| **Uyarlanabilir** | Özel (%65 – %92) | 1 – 4 kelime (ayarlanabilir) | Kendi eşik ve gecikme ayarını yapmak isteyenler |
| **Maksimum Destek** | Esnek | 4 kelimeye kadar | Zorlu telaffuz, uzak ses veya hızlı konuşmacılar |

</details>

---

## 🧰 Teknoloji Yığını

<div align="center">

![SwiftUI](https://img.shields.io/badge/SwiftUI-0D96F6?style=flat-square&logo=swift&logoColor=white)
![PDFKit](https://img.shields.io/badge/PDFKit-1C1C1E?style=flat-square&logo=apple&logoColor=white)
![AVFoundation](https://img.shields.io/badge/AVFoundation-2563EB?style=flat-square&logo=apple&logoColor=white)
![Vision OCR](https://img.shields.io/badge/Vision_OCR-0F766E?style=flat-square&logo=apple&logoColor=white)
![Cloud STT](https://img.shields.io/badge/7_Cloud_STT-13EF93?style=flat-square&logoColor=black)
![Gemini](https://img.shields.io/badge/Gemini_API-4285F4?style=flat-square&logo=google&logoColor=white)
![Keychain](https://img.shields.io/badge/iOS_Keychain-10B981?style=flat-square&logo=apple&logoColor=white)
![XcodeGen](https://img.shields.io/badge/XcodeGen-6366F1?style=flat-square)
![CodeQL](https://img.shields.io/badge/CodeQL-2088FF?style=flat-square&logo=github&logoColor=white)

</div>

---

## 📂 Proje Yapısı

<details>
<summary><b>📁 Tüm dizin ve modül ağacını aç</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # XcodeGen + xcodebuild CI ve imzasız .ipa üretimi
│   └── codeql.yml                   # Otomatik statik güvenlik analizi
├── project.yml                      # XcodeGen hedef ve derleme yapılandırması
├── PDFTakip/
│   ├── App/                         # Uygulama giriş noktası (PDFTakipApp)
│   ├── Audio/                       # Sınıf sesi işleme, Apple STT, Deepgram & 6 Bulut STT, PiP
│   ├── Core/                        # Eşleştirici, normalizasyon, OCR, PDF çıkarıcı, AI, Keychain, Kota takibi
│   ├── Models/                      # AppSettings, WordToken, kütüphane ve oturum modelleri
│   ├── ViewModels/                  # ReaderViewModel ve modüler uzantıları
│   ├── Views/                       # Okuyucu, Odak Modu, Kütüphane, Kelime Defteri, Ayarlar
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 15 kapsamlı birim ve dayanıklılık test paketi
└── PDFTakipUITests/                 # Arayüz otomasyon testleri
```

</details>

---

<a id="kurulum"></a>
## 🚀 Kurulum ve Derleme

### Ön Koşullar

- **macOS** ve **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Hızlı Başlangıç

```bash
# 1. Depoyu klonla
git clone https://github.com/thunderfwq-netizen/t-Lectio.git
cd t-Lectio

# 2. Xcode projesini oluştur
xcodegen generate

# 3. Xcode ile aç ve çalıştır
open PDFTakip.xcodeproj
```

### İsteğe Bağlı Bulut Anahtarları ve Harcama Limiti

Uygulama içinden yenilenen **Ayarlar → Servisler ve API** ekranına giderek:

- Üstteki 3 kartlı **Bağlantı Durumu** özetiyle aktif **Ses Motoru**, **Kelime AI (Gemini)** ve **Sıra AI** durumunu tek bakışta görebilirsin.
- Seçili bulut ses motorunun anahtarını açılır Keychain kartından **Yapıştır** düğmesiyle tek dokunuşla kaydedebilir; **Kullanım ve Kota** çubuğuyla tahmini `$` harcama, kalan ücretsiz dakika ve ElevenLabs canlı kredilerini takip edebilirsin.
- **Yapay Zekâ Anahtarları** bölümünde **Google Gemini**, **Groq (~180 ms)** ve **Cloudflare Workers AI** anahtarlarını ayrı açılır kartlarda yönetebilir; görsel **Aktif Yedekleme Zinciri** (`Groq → Cloudflare → Gemini`) ile sıra uyarısı önceliğini ve kelime anlamı açıklamasını kontrol edebilirsin.

> [!IMPORTANT]
> API anahtarları hiçbir zaman kaynak koda veya `Info.plist` dosyasına yazılmaz; yalnızca cihazın şifreli **iOS Keychain** kasasında saklanır.

### CI/CD (GitHub Actions)

`.github/workflows/build-ios.yml` iş akışı her `push` ve `pull_request` adımında projeyi `XcodeGen` ile üretir, test paketlerini doğrular ve dağıtıma hazır imzasız `.ipa` paketini otomatik oluşturur.

---

<a id="testler"></a>
## 🧪 Test ve Kalite Güvencesi

<details>
<summary><b>✅ 15 Birim Test Paketi + UI Testleri</b></summary>
<br/>

| Kategori | Test Paketleri |
| :--- | :--- |
| **Eşleştirme & Dil** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Gerçek Zamanlı Takip** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Ses, Ağ & Dayanıklılık** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests`, `PartialGuardAndCloudSTTTests` |
| **Uygulama & Kalıcılık** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests`, `PDFExtractorTests` |
| **Arayüz Otomasyonu** | `PDFTakipUITests` |

</details>

### Fiziksel Cihaz Doğrulaması (iPhone 15 · iOS 27.0 — 22 Aralık 2026)

Gerçek **iPhone 15 (`iPhone15,4`)** üzerinde **18/19 senaryo GEÇTİ, 1 senaryo KISMI** (ayrıntılar: [`DEVICE_TEST_MATRIX.md`](DEVICE_TEST_MATRIX.md)):

| Test / Senaryo | Doğrulanan Ölçüm | Durum |
| :--- | :--- | :---: |
| **Yerleşik 4'lü Benchmark** | 500/500 sıralı eşl. ort. `0.011 ms` (P95 `0.016 ms`), `22/22` bozuk/aksanlı, `10 syf` PDFKit `60.8 ms` (`+1.2 MB`), `60 FPS`, UI `0.00 ms` | **GEÇTİ** |
| **25 Dk Arka Plan + PiP (Aktif Oyun)** | 316 syf / 99.471 kel. Deepgram oturumu; 0 crash, `136.4 → 143.8 MB` (`+7.4 MB` delta, pik `236 MB`), `60 FPS`, ısı `Normal` | **GEÇTİ** |
| **Uçak Modu → Fallback → Bulut Dönüşü** | Çevrimdışı Apple düşüşü ve ağ gelince otomatik Deepgram dönüşü (`129.5 → 121.5 MB`, `0 MB` delta, `60 FPS`) | **GEÇTİ** |
| **Siri / Çağrı / Bluetooth & Sıra Uyarısı** | Siri otomatik toparlama, gelen çağrı, Bluetooth kulaklık canlı geçiş, arka plan PiP `SIRA SENDE` + yerel bildirim | **GEÇTİ** |
| **400 Syf Stres, Ardışık OCR & Yedekleme** | 50+ MB çift sütun (pik `177 MB → 109.9 MB`), 301+199 syf OCR (pik `227.7 → 123 MB`), JSON yedek/geri yükleme + Gemini kartı | **GEÇTİ** |
| **Çoklu Bulut STT & `X-Goog-Api-Key`** | Deepgram EU canlı + Google Cloud 403 otomatik Cihaz İçi fallback doğrulandı; faturalı Google Cloud akışı kartlı hesap gerektirir | **KISMI** |

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

CI iş akışı her push'ta `PDFTakipTests` birim testlerini çalıştırır (`PDFTakipUITests` isteğe bağlı / yerel simülatörde çalıştırılır). Kod stili `.swiftformat` ve `.swiftlint.yml` kurallarıyla korunur; güvenlik denetimleri `codeql.yml` üzerinden otomatik yürütülür.

---

<a id="gizlilik"></a>
## 🔒 Gizlilik ve Güvenlik

- **Sıfır Gömülü Gizli Bilgi:** Anahtarlar yalnızca cihaz içi `Keychain` üzerinde tutulur.
- **Çevrimdışı Öncelikli Mimari:** Apple Cihaz İçi Tanıma ve sistem sözlüğü internet bağlantısı gerektirmez.
- **Şeffaf Veri Akışı:** Yapay zekâ kelime açıklaması yalnızca kullanıcı etkinleştirdiğinde ilgili kelime ve cümle bağlamını gönderir; `PrivacyInfo.xcprivacy` manifesti (UserDefaults ve FileTimestamp API'leri) projeye dahildir.

---

<div align="center">

**t'Lectio** — *Dinler, takip eder, sıranı kaçırmanı önler.*

</div>
