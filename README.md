<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light.png">
  <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src=".github/assets/hero-dark.png" width="100%">
</picture>

<br/>
<br/>

**<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe** &nbsp;·&nbsp; **[<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](.github/docs/README.en.md)** &nbsp;·&nbsp; **[<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](.github/docs/README.es.md)**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Bulut%20Motoru-0EA5E9?style=for-the-badge)](#karsilastirma)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)

<br/>

**[Özellikler](#ozellikler)** &nbsp;·&nbsp;
**[Nasıl Çalışır?](#mimari)** &nbsp;·&nbsp;
**[Motor & Profiller](#karsilastirma)** &nbsp;·&nbsp;
**[Kurulum](#kurulum)** &nbsp;·&nbsp;
**[Ekran Görüntüleri](#ekran-goruntuleri)** &nbsp;·&nbsp;
**[Testler](#testler)** &nbsp;·&nbsp;
**[Gizlilik](#gizlilik)** &nbsp;·&nbsp;
**[Destek](.github/SUPPORT.md)**

</div>

---

> [!TIP]
> **Sıfır kurulumla çevrimdışı başla:** `t'Lectio`, Apple Cihaz İçi Ses Tanıma ve yerleşik iOS sözlüğü sayesinde hiçbir API anahtarı olmadan doğrudan çalışır. Bulut hassasiyeti veya yapay zekâ kelime açıklaması istediğinde seçtiğin motorun anahtarını uygulama içinden tek dokunuşla güvenle ekleyebilirsin.


> **Arayüz ve Konuşma Dili:** Uygulama arayüzü şu an **Türkçe** olarak sunulmaktadır; canlı konuşma tanıma ve PDF kelime takibi ise **7 dili** (TR, EN, DE, FR, ES, IT, AR) destekler.

## 🎯 Neden t'Lectio?

Derslerde, 900+ kişilik amfilerde, seminerlerde veya uzun PDF okumalarında konuşmacıyı yakalamak, gözünü metinden ayırdığında kaldığın satırı tekrar bulmak ve sıran geldiğinde kaçırmamak için tasarlandı:

- **Düşük gecikmeli görsel takip:** `PDFKit` üzerinde sıfır annotation yüküyle çalışan özel `CALayer` vurgu katmanı ve 3 saniyelik manuel kaydırma koruması.
- **Metin dışı konuşmaya dayanıklı:** Konuşmacı PDF dışına çıkıp açıklama yaptığında takibi bozmaz, bekler ve metne döndüğünde otomatik kilitlenir.
- **Büyük Amfi Modu (Uzak Ses Yazılım Profili):** Tek anahtarla açılıp kapanabilen özel profil; uzak ses, yankı bastırma, geniş fonetik kurtarma ve 4 darbeli tetik uyarısını devreye alır, kapatınca önceki ayarlarını geri yükler (900+ kişilik salon için yazılımsal profil doğrulaması; akustik saha kaydı kapsamı için `DEVICE_TEST_MATRIX.md`).
- **Taranmış PDF'lerde bile tam destek:** Metin katmanı olmayan belgelerden termal ve pil durumuna duyarlı cihaz içi **Vision OCR** ile canlı vurgulama için geçici kelime ve koordinat haritası çıkarır (orijinal PDF değiştirilmez, kalıcı metin katmanı yazılmaz).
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
      <h3>🏛️ Büyük Amfi Modu (Uzak Ses Profili)</h3>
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


<a id="ekran-goruntuleri"></a>
## 📱 Gerçek Uygulama Ekran Görüntüleri (iPhone 15 · iOS 27.0)

> Sayfa başındaki kapak görseli temsili tanıtım grafiğidir; aşağıdaki 5 görsel ise **iPhone 15 (`iPhone15,4`) · iOS 27.0** üzerinde 22 Aralık 2026 tarihli fiziksel cihaz doğrulamasından alınan **gerçek uygulama ekran görüntüleridir** (kişisel belge adları anonimleştirilmiştir).

<table>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Odak Modu ve Canlı Kelime Vurgusu" width="220"><br/>
      <b>Odak Modu ve Canlı Vurgu</b><br/><sub>PDF üzerinde gerçek zamanlı kelime takibi</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Arka Plan PiP Küçük Kartı" width="220"><br/>
      <b>Arka Plan PiP Küçük Kartı</b><br/><sub>Başka uygulama açıkken canlı takip ve Sıra Sende uyarısı</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="Okuyucu ve Canlı Telemetri HUD" width="220"><br/>
      <b>Okuyucu ve Telemetri HUD</b><br/><sub>Canlı RAM, FPS ve eşleştirme izleme katmanı</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Ses Motoru ve Erişilebilirlik Ayarları" width="220"><br/>
      <b>Ses ve Erişilebilirlik Ayarları</b><br/><sub>9 motor seçimi ve Büyük Amfi uzak ses profili</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/device-benchmark-iphone15.jpg" alt="Yerleşik 4'lü Donanım Benchmark" width="220"><br/>
      <b>Yerleşik 4'lü Benchmark</b><br/><sub>500 kelime bellek içi eşleştirme ve stres testi</sub>
    </td>
    <td align="center" width="33%">
      <b>Ayrıntılı Test Kayıtları</b><br/><sub><a href=".github/docs/DEVICE_TEST_MATRIX.md">DEVICE_TEST_MATRIX.md</a> · <a href=".github/docs/PRIVACY.md">PRIVACY.md</a></sub>
    </td>
  </tr>
</table>

---

<a id="karsilastirma"></a>
## ⚙️ Ses Motorları ve Tolerans Profilleri

| Ses Motoru | Çalışma Biçimi | API Anahtarı | Öne Çıkan Avantaj |
| :--- | :--- | :---: | :--- |
| **Apple Yeni Nesil (`SpeechAnalyzer`, iOS 26+)** | Cihaz içi (dil modeli yoksa ilk seferde Apple'dan indirir; kurulum sonrası çevrimdışı) | Gerekmez | Sıfır API kurulumu, çevrimdışı öncelikli |
| **Apple Klasik (`SFSpeechRecognizer`)** | Yerel destek varsa cihaz içi; yoksa Apple Bulut kullanabilir (45 sn rotasyon) | Gerekmez | Geniş iOS 18+ uyumluluğu |
| **Deepgram Nova-3** | Gerçek zamanlı WebSocket | Gerekli | Düşük gecikme, anahtar kelime (`keyterm`) desteği |
| **Speechmatics** | Gerçek zamanlı WebSocket (AB) | Gerekli | Güçlü aksan ve gürültülü ortam doğruluğu |
| **AssemblyAI (3.7 Realtime)** | Gerçek zamanlı WebSocket | Gerekli | Hızlı canlı akış entegrasyonu |
| **Google Cloud STT** | Canlı ses akışı (`X-Goog-Api-Key`) | Gerekli | Geniş dil kapsamı ve Google Cloud entegrasyonu |
| **Gladia (AB Sunucu)** | Canlı V2 WebSocket (AB) | Gerekli | Avrupa sunucusu ve çok dilli akış |
| **Azure AI Speech** | Canlı ses akışı (Bölge seçmeli) | Gerekli | Bölge seçimi ve kurumsal dil desteği |
| **ElevenLabs Scribe** | Gerçek zamanlı WebSocket | Gerekli | Uygulama içi canlı kredi sorgulama |

> **Fiyat ve Kota Notu (Son kontrol: 23 Aralık 2026):** Sağlayıcıların ücretsiz kredileri ve saatlik tarifeleri dönemsel olarak değişebildiği için ayrıntılı maliyet karşılaştırması [GitHub Wiki — Ses Motorları ve Maliyet Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Ses-Motorlari-ve-Maliyet-Analizi) sayfasında tutulmaktadır (Wiki: 30 sayfa — 10 TR / 10 EN / 10 ES).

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
t-Lectio/
├── .github/
│   ├── workflows/
│   │   ├── build-ios.yml            # XcodeGen 2.42.0 + xcodebuild CI, PDFTakipTests ve imzasız .ipa üretimi
│   │   ├── codeql.yml               # Haftalık (Pazar 03:00 UTC) + manuel statik güvenlik analizi
│   │   └── docs-check.yml           # Markdown, bağlantı, anchor ve 3 dilli README kalite kontrolü
│   ├── ISSUE_TEMPLATE/              # Hata bildirimi ve özellik talebi şablonları
│   └── PULL_REQUEST_TEMPLATE.md     # Pull Request doğrulama kontrol listesi
├── project.yml                      # XcodeGen hedef ve derleme yapılandırması
├── CHANGELOG.md                     # Sürüm geçmişi (1.0.0, 1.0.1 ön sürümleri)
├── CODE_OF_CONDUCT.md               # Topluluk davranış kuralları (Contributor Covenant 2.1)
├── CONTRIBUTING.md                  # Katkı ve geliştirici rehberi
├── DEVICE_TEST_MATRIX.md            # Fiziksel cihaz test matrisi (iPhone 15 · iOS 27.0)
├── LICENSE                          # MIT Lisansı
├── PRIVACY.md                       # Gizlilik politikası, Keychain ve veri akışı
├── SECURITY.md                      # Güvenlik politikası (1.0.x ön sürüm)
├── SUPPORT.md                       # Destek ve yardım merkezi
├── PDFTakip/
│   ├── App/                         # Uygulama giriş noktası (PDFTakipApp)
│   ├── Audio/                       # Sınıf sesi işleme, Apple STT, Deepgram & 6 Bulut STT, PiP
│   ├── Core/                        # Eşleştirici, normalizasyon, OCR, PDF çıkarıcı, AI, Keychain, Kota takibi
│   ├── Models/                      # AppSettings, WordToken, kütüphane ve oturum modelleri
│   ├── ViewModels/                  # ReaderViewModel ve modüler uzantıları
│   ├── Views/                       # Okuyucu, Odak Modu, Kütüphane, Kelime Defteri, Ayarlar
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 15 birim test paketi (108 func test* metodu)
└── PDFTakipUITests/                 # 1 arayüz otomasyon paketi (5 func test* metodu)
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

`.github/workflows/build-ios.yml` iş akışı `main`/`master` dallarına yapılan kod `push`, `pull_request` ve `v*` etiketlerinde (`**.md`, `LICENSE` ve `.gitignore` değişiklikleri `paths-ignore` ile hariç tutulur) projeyi `XcodeGen 2.42.0` ile üretir, `PDFTakipTests` paketini çalıştırır ve imzasız `tLectio.ipa` + `.sha256` çıktısını oluşturur. `.github/workflows/docs-check.yml` her dokümantasyon/görsel değişikliğinde Markdown ve bağlantı doğrulaması yapar; `.github/workflows/codeql.yml` ise haftalık Pazar 03:00 UTC ve manuel tetikleme ile çalışır.

---

<a id="testler"></a>
## 🧪 Test ve Kalite Güvencesi

<details>
<summary><b>✅ 15 Birim Test Paketi (108 Test Metodu) + UI Testleri (5 Metot)</b></summary>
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

Gerçek **iPhone 15 (`iPhone15,4`)** üzerinde **18/19 senaryo GEÇTİ, 1 senaryo KISMI** (ayrıntılar: [`DEVICE_TEST_MATRIX.md`](.github/docs/DEVICE_TEST_MATRIX.md)):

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

CI iş akışı belge-dışı (`paths-ignore` dışı) kod push/PR'larında `PDFTakipTests` birim testlerini ve zorunlu kalite kapısını (`try!`/`as!`, sabit API anahtarı, `plutil -lint`) çalıştırır (`PDFTakipUITests` yerel simülatörde çalıştırılır). `.swiftformat` ve `.swiftlint.yml` yapılandırma dosyaları yerel geliştirici kontrolleri için depoda yer alır (henüz CI'da otomatik adım olarak çalışmaz); statik güvenlik taramaları `codeql.yml` ile haftalık Pazar 03:00 UTC ve manuel olarak yürütülür.

---

<a id="gizlilik"></a>
## 🔒 Gizlilik ve Güvenlik

- **Sıfır Gömülü Gizli Bilgi:** Anahtarlar yalnızca cihaz içi `Keychain` üzerinde tutulur.
- **Çevrimdışı Öncelikli Mimari:** PDF dosyaları, Vision OCR ve sistem sözlüğü cihaz içinde çalışır. Apple Yeni Nesil (`SpeechAnalyzer`) yalnızca dil modeli cihazda yoksa ilk kurulumda indirme yapar, ardından çevrimdışı çalışır; Apple Klasik (`SFSpeechRecognizer`) ise yerel destek yoksa Apple Bulut kullanabilir.
- **Şeffaf Veri Akışı (Bulut STT ve AI Ayrımı):** PDF dosyaları ve Vision OCR tamamen cihaz içinde işlenir. İsteğe bağlı bir bulut konuşma tanıma motoru (Deepgram, Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech veya ElevenLabs) seçildiğinde, canlı mikrofon sesi kullanıcının kendi API anahtarıyla doğrudan seçili üçüncü taraf STT sağlayıcısına aktarılır. Yapay zekâ kelime açıklaması ise yalnızca kullanıcı tetiklediğinde ilgili kelime ve cümle bağlamını gönderir. `PrivacyInfo.xcprivacy` manifesti projeye dahildir. Ayrıntılı veri akışı ve kullanıcı hakları için [`PRIVACY.md`](.github/docs/PRIVACY.md) belgesini inceleyin.

---

<div align="center">

**t'Lectio** — *Dinler, takip eder, sıranı kaçırmanı önler.* · [MIT Lisansı](LICENSE) · [Gizlilik](.github/docs/PRIVACY.md) · [Destek](.github/SUPPORT.md) · [GitHub Wiki (30 Sayfa)](https://github.com/thunderfwq-netizen/t-Lectio/wiki)

</div>
