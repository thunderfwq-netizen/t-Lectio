<a id="lang-tr"></a>

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light.png">
  <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src=".github/assets/hero-dark.png" width="100%">
</picture>

<br/>
<br/>

**<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe** &nbsp;·&nbsp; **[<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](#lang-en)** &nbsp;·&nbsp; **[<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](#lang-es)**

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

## 🎯 Neden t'Lectio?

Derslerde, 900+ kişilik amfilerde, seminerlerde veya uzun PDF okumalarında konuşmacıyı yakalamak, gözünü metinden ayırdığında kaldığın satırı tekrar bulmak ve sıran geldiğinde kaçırmamak için tasarlandı:

- **Milisaniye düzeyinde görsel takip:** `PDFKit` üzerinde sıfır annotation yüküyle çalışan özel `CALayer` vurgu katmanı ve 3 saniyelik manuel kaydırma koruması.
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
├── PDFTakipTests/                   # 13 kapsamlı birim ve dayanıklılık test paketi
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
git clone <repo-url>
cd PDFTakip

# 2. Xcode projesini oluştur
xcodegen generate

# 3. Xcode ile aç ve çalıştır
open PDFTakip.xcodeproj
```

### İsteğe Bağlı Bulut Anahtarları ve Harcama Limiti

Uygulama içinden **Ayarlar → Bağlantılar, Anahtarlar ve Demo** ekranına giderek:

- Seçili ses motorunun resmi anahtar sayfasını tek dokunuşla açabilir, **Yapıştır** düğmesiyle anahtarını doğrudan **iOS Keychain**'e kaydedebilirsin (ekranda yalnızca o an seçili motorun alanı görünür).
- Seçili bulut motoru için canlı kullanım süresini, tahmini `$` maliyetini, ücretsiz kota çubuğunu ve özel harcama uyarı limitini takip edebilir; ElevenLabs için canlı kredi sorgusu yapabilirsin.
- İsteğe bağlı **Gemini API Anahtarı** ile bağlama göre kelime açıklaması ve akıllı sıra uyarısını açabilirsin.

> [!IMPORTANT]
> API anahtarları hiçbir zaman kaynak koda veya `Info.plist` dosyasına yazılmaz; yalnızca cihazın şifreli **iOS Keychain** kasasında saklanır.

### CI/CD (GitHub Actions)

`.github/workflows/build-ios.yml` iş akışı her `push` ve `pull_request` adımında projeyi `XcodeGen` ile üretir, test paketlerini doğrular ve dağıtıma hazır imzasız `.ipa` paketini otomatik oluşturur.

---

<a id="testler"></a>
## 🧪 Test ve Kalite Güvencesi

<details>
<summary><b>✅ 13 Birim Test Paketi + UI Testleri</b></summary>
<br/>

| Kategori | Test Paketleri |
| :--- | :--- |
| **Eşleştirme & Dil** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Gerçek Zamanlı Takip** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Ses, Ağ & Dayanıklılık** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests` |
| **Uygulama & Kalıcılık** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests` |
| **Arayüz Otomasyonu** | `PDFTakipUITests` |

</details>

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Kod stili `.swiftformat` ve `.swiftlint.yml` kurallarıyla korunur; güvenlik denetimleri `codeql.yml` üzerinden otomatik yürütülür.

---

<a id="gizlilik"></a>
## 🔒 Gizlilik ve Güvenlik

- **Sıfır Gömülü Gizli Bilgi:** Anahtarlar yalnızca cihaz içi `Keychain` üzerinde tutulur.
- **Çevrimdışı Öncelikli Mimari:** Apple Cihaz İçi Tanıma ve sistem sözlüğü internet bağlantısı gerektirmez.
- **Şeffaf Veri Akışı:** Yapay zekâ kelime açıklaması yalnızca kullanıcı etkinleştirdiğinde ilgili kelime ve cümle bağlamını gönderir; `PrivacyInfo.xcprivacy` bildirimi eksiksizdir.

---

<div align="center">

**t'Lectio** — *Dinler, takip eder, sıranı kaçırmanı önler.*

</div>

---

<a id="lang-en"></a>
<details>
<summary><h2><img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> &nbsp;English — Click to open English README</h2></summary>

<br/>

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-en.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-en.png">
  <img alt="t'Lectio — Real-Time Audio-Based PDF Reading Assistant" src=".github/assets/hero-dark-en.png" width="100%">
</picture>

<br/>
<br/>

**[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](#lang-tr)** &nbsp;·&nbsp; **<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English** &nbsp;·&nbsp; **[<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](#lang-es)**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Cloud%20Engines-0EA5E9?style=for-the-badge)](#comparison)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Features](#features)** &nbsp;·&nbsp;
**[How It Works](#architecture)** &nbsp;·&nbsp;
**[Engine & Profiles](#comparison)** &nbsp;·&nbsp;
**[Setup](#setup)** &nbsp;·&nbsp;
**[Tests](#tests)** &nbsp;·&nbsp;
**[Privacy](#privacy)**

</div>

---

> [!TIP]
> **Get started offline with zero setup:** `t'Lectio` works directly without any API keys, thanks to Apple’s on-device speech recognition and the built-in iOS dictionary. When you need cloud-based accuracy or AI-powered word definitions, you can securely add the key for your chosen engine with a single tap right from within the app.

## 🎯 Why t'Lectio?

Designed to help you keep up with the speaker in lectures, 900+-seat auditoriums, seminars, or while reading long PDFs; to find the line you left off when you take your eyes off the text; and to ensure you don’t miss your turn when it comes:

- **Millisecond-level visual tracking:** A custom `CALayer` highlight layer running on `PDFKit` with zero annotation overhead and 3-second manual scroll protection.
- **Resistant to off-text speech:** It doesn’t lose track when the speaker steps outside the PDF to make a comment; it waits and automatically locks back onto the text when the speaker returns.
- **Large Auditorium Mode (900+ People):** A special mode that can be turned on and off with a single button; it activates distant voice detection, echo suppression, extensive phonetic recovery, and a powerful 4-pulse trigger alert, and restores your personal settings when turned off.
- **Full support even for scanned PDFs:** Makes documents without a text layer instantly searchable using the **Vision OCR** engine, which is sensitive to thermal and battery conditions.
- **Stays with you even when you’re in another app:** View the stream with the floating **Picture-in-Picture (PiP)** card in the background; when your name or trigger word is heard, return to the text with a single tap via vibration and a notification.

---

<a id="features"></a>
## ✨ Key Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Real-Time PDF Tracking</h3>
      Instantly highlights the spoken word on the PDF page, smoothly scrolls down the page, and reduces eye strain with line/region zoom.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 Speech Engines and Usage Limits</h3>
      Switch between <b>Apple (On-Device)</b>, <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure, and ElevenLabs</b>; a dedicated key screen for the selected engine and real-time quota/usage tracking.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Large Amphitheater Mode (900+ People)</h3>
      A dedicated mode independent of other settings: a distant voice profile for high-ceilinged, echo-prone halls, a 10-second trigger buffer, and automatic return to previous settings when turned off.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Smart Turn Alert</h3>
      Provides instant vibration, a notification, and optional Gemini context support when your name or specified trigger words are detected in both PDF text and off-PDF speech.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Customizable Tolerance</h3>
      Adapts to each speaker with letter confusion tolerance, phonetic pronunciation support, word-skipping protection, <b>Match Threshold</b>, and <b>Non-PDF Speech Delay</b> sliders.
    </td>
    <td width="50%" valign="top">
      <h3>✨ AI Word Meaning</h3>
      Displays the meaning, usage, and synonyms of the tapped word based on the sentence context on a card; saves it to the <b>Word Book</b> with a single tap.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Focus Mode and Theme Studio</h3>
      A distraction-free, typography-focused reading flow with visual previews of <b>Light / Sepia / Dark</b> reading modes and library themes, plus a built-in User Guide.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence and Backup</h3>
      Reading speed (WPM), session confidence score, skipped words, persistent reading history, and single-file <b>JSON</b> backup/restore for all data.
    </td>
  </tr>
</table>

---

<a id="architecture"></a>
## 🧭 System Architecture

```mermaid
flowchart LR
    A["🎙️ Microphone / Classroom & Amphitheater Audio"] --> B["ClassroomAudioProcessor<br/>Gain & Noise Suppression"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>On-Device"]
    C --> D2["Deepgram & 6 Cloud STT<br/>Live Streaming + Quota Tracking"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Auto-Scroll & Zoom"]
    E --> G["🔔 Turn Alert<br/>Vibration + Notification"]
    E --> H["🪟 Card View & Focus Mode"]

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

<a id="comparison"></a>
## ⚙️ Voice Engines and Tolerance Profiles

| Voice Engine | Operating Mode | Free Quota / Credits | Key Benefit |
| :--- | :--- | :--- | :--- |
| **Apple Next-Gen / Classic** | On-device (Offline) | Unlimited free | Zero API setup, maximum privacy |
| **Deepgram Nova-3 (Pro)** | Real-time WebSocket | $200 one-time credit (~690 hours) | Very low latency, keyword (keyterm) support |
| **Speechmatics (Linden/Melia)** | Real-time WebSocket (EU) | $100 one-time credit (~330–500 hours) | Strong accuracy in accented speech and noisy environments |
| **AssemblyAI (3.7 Realtime)** | Real-time WebSocket | $50 one-time credit (~166 hours) | Quick setup without requiring a credit card |
| **Google Cloud STT** | Live audio streaming | 60 min/month + $300 for new accounts (~312 hours) | Wide language support and Google Cloud integration |
| **Gladia (EU Server)** | Live V2 WebSocket (EU) | €50 free credit (~73–130 hours) | European server and seamless multilingual support |
| **Azure AI Speech** | Live audio streaming (Region selectable) | 5 hours free per month (F0 plan) | Free quota renewed every month |
| **ElevenLabs Scribe** | Real-time WebSocket | 10,000 credits per month (~25–30 min/month) | One-tap live credit check within the app |

<details>
<summary><b>🎚️ View Pronunciation and Tolerance Profiles</b></summary>
<br/>

| Profile | Match Threshold | Word Skipping | Who Is It For? |
| :--- | :---: | :---: | :--- |
| **Standard** | Balanced (~80%) | Single-word preservation | Clear and fluent reading environments |
| **Adaptive** | Custom (65%–92%) | 1–4 words (adjustable) | For those who want to set their own threshold and delay settings |
| **Maximum Support** | Flexible | Up to 4 words | Challenging pronunciation, distant speech, or fast-talking speakers |

</details>

---

## 🧰 Technology Stack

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

## 📂 Project Structure

<details>
<summary><b>📁 Expand the entire directory and module tree</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # XcodeGen + xcodebuild for CI and unsigned .ipa generation
│   └── codeql.yml                   # Automatic static security analysis
├── project.yml                      # XcodeGen target and build configuration
├── PDFTakip/
│   ├── App/                         # Application entry point (PDFTakipApp)
│   ├── Audio/                       # Classroom audio processing, Apple STT, Deepgram & 6 Cloud STT, PiP
│   ├── Core/                        # Matcher, normalization, OCR, PDF extractor, AI, Keychain, quota tracking
│   ├── Models/                      # AppSettings, WordToken, library, and session models
│   ├── ViewModels/                  # ReaderViewModel and modular extensions
│   ├── Views/                       # Reader, Focus Mode, Library, Word Book, Settings
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # A comprehensive package of 13 unit and robustness tests
└── PDFTakipUITests/                 # UI automation tests
```

</details>

---

<a id="setup"></a>
## 🚀 Installation and Compilation

### Prerequisites

- **macOS** and **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Quick Start

```bash
# 1. Clone the repository
git clone <repo-url>
cd PDFTakip

# 2. Create the Xcode project
xcodegen generate

# 3. Open and run with Xcode
open PDFTakip.xcodeproj
```

### Optional Cloud Keys and Spending Limit

Go to **Settings → Connections, Keys, and Demo** within the app:

- You can open the official key page for the selected voice engine with a single tap and save the key directly to the **iOS Keychain** using the **Paste** button (only the field for the currently selected engine is visible on the screen).
- You can track the real-time usage duration, estimated cost in `$`, free quota bar, and custom spending alert limit for the selected cloud engine; you can also perform a real-time credit query for ElevenLabs.
- With an optional **Gemini API Key**, you can enable contextual word explanations and smart turn alerts.

> [!IMPORTANT]
> API keys are never written to the source code or the `Info.plist` file; they are stored only in the device’s encrypted **iOS Keychain**.

### CI/CD (GitHub Actions)

The `.github/workflows/build-ios.yml` workflow builds the project with `XcodeGen` on every `push` and `pull_request`, verifies the test packages, and automatically generates a distribution-ready, unsigned `.ipa` package.

---

<a id="tests"></a>
## 🧪 Testing and Quality Assurance

<details>
<summary><b>✅ 13 Unit Test Suites + UI Tests</b></summary>
<br/>

| Category | Test Suites |
| :--- | :--- |
| **Matching & Language** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Real-Time Tracking** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Audio, Network & Robustness** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests` |
| **Application & Persistence** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests` |
| **UI Automation** | `PDFTakipUITests` |

</details>

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Code style is enforced using `.swiftformat` and `.swiftlint.yml` rules; security checks are automatically run via `codeql.yml`.

---

<a id="privacy"></a>
## 🔒 Privacy and Security

- **Zero Embedded Sensitive Information:** Keys are stored only in the on-device `Keychain`.
- **Offline-First Architecture:** Apple On-Device Recognition and the system dictionary do not require an internet connection.
- **Transparent Data Flow:** The AI word explanation sends the relevant word and sentence context only when the user enables it; the `PrivacyInfo.xcprivacy` declaration is complete.

---

<div align="center">

**t'Lectio** — *Listens, tracks, and prevents you from missing your turn.*

</div>

</details>

<a id="lang-es"></a>
<details>
<summary><h2><img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> &nbsp;Español — Haz clic para abrir el README en español</h2></summary>

<br/>

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-es.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-es.png">
  <img alt="t'Lectio — Asistente de seguimiento de PDF con voz en tiempo real" src=".github/assets/hero-dark-es.png" width="100%">
</picture>

<br/>
<br/>

**[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](#lang-tr)** &nbsp;·&nbsp; **[<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](#lang-en)** &nbsp;·&nbsp; **<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20STT%20en%20la%20nube-0EA5E9?style=for-the-badge)](#comparacion)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Características](#caracteristicas)** &nbsp;·&nbsp;
**[¿Cómo funciona?](#arquitectura)** &nbsp;·&nbsp;
**[Motor y perfiles](#comparacion)** &nbsp;·&nbsp;
**[Instalación](#instalacion)** &nbsp;·&nbsp;
**[Pruebas](#pruebas)** &nbsp;·&nbsp;
**[Privacidad](#privacidad)**

</div>

---

> [!TIP]
> **Empieza sin conexión y sin necesidad de instalación:** `t'Lectio` funciona directamente sin necesidad de ninguna clave API gracias al reconocimiento de voz integrado en los dispositivos Apple y al diccionario incorporado de iOS. Cuando necesites precisión en la nube o una explicación de palabras mediante inteligencia artificial, puedes añadir de forma segura la clave del motor que elijas desde la propia aplicación con un solo toque.

## 🎯 ¿Por qué t'Lectio?

Está diseñado para seguir al ponente en clases, en aulas con más de 900 personas, en seminarios o durante largas lecturas de PDF; para volver a encontrar la línea en la que te quedaste cuando apartas la vista del texto y para no perderte tu turno cuando te llegue:

- **Seguimiento visual a nivel de milisegundos:** capa de resaltado `CALayer` personalizada que funciona sobre `PDFKit` sin carga de anotaciones y con protección contra el desplazamiento manual de 3 segundos.
- **Resistente al discurso fuera del texto:** cuando el ponente sale del PDF para hacer una explicación, el seguimiento no se interrumpe, espera y se bloquea automáticamente al volver al texto.
- **Modo «Gran Auditorio» (más de 900 personas):** modo especial que se activa y desactiva con un solo botón; activa la detección de voz a distancia, la supresión de eco, la recuperación fonética ampliada y una potente alerta de activación de 4 pulsos; al desactivarlo, restaura tus ajustes personales.
- **Compatibilidad total incluso con PDF escaneados:** permite buscar al instante en documentos sin capa de texto gracias al motor **Vision OCR**, sensible a la temperatura y al estado de la batería.
- **Te acompaña incluso cuando estás en otra aplicación:** visualiza el flujo con la **«Tarjeta pequeña» (PiP)** flotando en segundo plano; cuando oigas tu nombre o la palabra de activación, vuelve al texto con un solo toque gracias a la vibración y la notificación.

---

<a id="caracteristicas"></a>
## ✨ Características destacadas

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Seguimiento de PDF en tiempo real</h3>
      Resalta al instante la palabra pronunciada en la página del PDF, desplaza la página de forma fluida hacia abajo y reduce la fatiga visual gracias al zoom de línea o zona.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 motores de voz y límite de consumo</h3>
      Alterna entre <b>Apple (integrado en el dispositivo)</b>, <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure y ElevenLabs</b>; pantalla de clave específica para cada motor seleccionado y seguimiento en tiempo real de la cuota y el consumo.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Modo «Gran Auditorio» (más de 900 personas)</h3>
      Modo especial independiente de otros ajustes: perfil de sonido a distancia para salas con techos altos y eco, búfer de activación de 10 segundos y retorno automático a los ajustes anteriores al desactivarlo.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Aviso inteligente de turno</h3>
      Cuando se detecta tu nombre o las palabras clave que hayas definido, tanto en el texto del PDF como en el habla fuera del PDF, se activa una vibración instantánea, una notificación y, opcionalmente, soporte contextual de Gemini.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Tolerancia personalizable</h3>
      Se adapta a cada hablante mediante las barras de «Confusión de letras», «Ayuda a la pronunciación fonética», «Protección contra omisión de palabras», <b>«Umbral de coincidencia»</b> y <b>«Retraso en conversaciones fuera del PDF»</b>.
    </td>
    <td width="50%" valign="top">
      <h3>✨ Significado de las palabras con IA</h3>
      Muestra en una ficha el significado, el uso y los sinónimos de la palabra seleccionada según el contexto de la frase; se guarda en el <b>«Cuaderno de palabras»</b> con un solo toque.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Modo de concentración y Estudio de temas</h3>
      Flujo de lectura centrado en la tipografía sin distracciones, con opciones de lectura <b>«Claro» / «Sepia» / «Oscuro»</b> con vista previa visual, y temas de biblioteca, además de una guía de uso integrada.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence y Copia de seguridad</h3>
      Velocidad de lectura (WPM), índice de confianza de la sesión, palabras omitidas, historial de lectura permanente y copia de seguridad/restauración en un único archivo <b>JSON</b> para todos los datos.
    </td>
  </tr>
</table>

---

<a id="arquitectura"></a>
## 🧭 Arquitectura del sistema

```mermaid
flowchart LR
    A["🎙️ Micrófono / Sonido de aula y auditorio"] --> B["ClassroomAudioProcessor<br/>Ganancia y supresión de ruido"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>Integrado en el dispositivo"]
    C --> D2["Deepgram y 6 STT en la nube<br/>Transmisión en directo + seguimiento de cuotas"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Desplazamiento automático y zoom"]
    E --> G["🔔 Aviso de turno<br/>Vibración + notificación"]
    E --> H["🪟 Tarjeta pequeña y modo de concentración"]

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

<a id="comparacion"></a>
## ⚙️ Motores de voz y perfiles de tolerancia

| Motor de voz | Modo de funcionamiento | Cuota gratuita / Crédito | Ventaja destacada |
| :--- | :--- | :--- | :--- |
| **Apple Nueva generación / Clásico** | Integrado en el dispositivo (sin conexión) | Gratuito ilimitado | Sin configuración de API, máxima privacidad |
| **Deepgram Nova-3 (Pro)** | WebSocket en tiempo real | 200 $ de crédito único (~690 horas) | Latencia muy baja, compatibilidad con palabras clave (keyterm) |
| **Speechmatics (Linden/Melia)** | WebSocket en tiempo real (UE) | Crédito único de 100 $ (~330–500 horas) | Gran precisión con acentos y en entornos ruidosos |
| **AssemblyAI (3.7 Realtime)** | WebSocket en tiempo real | Crédito único de 50 $ (~166 horas) | Configuración rápida sin necesidad de tarjeta de crédito |
| **Google Cloud STT** | Transmisión de audio en directo | 60 min mensuales + 300 $ para cuentas nuevas (~312 horas) | Amplia variedad de idiomas e integración con Google Cloud |
| **Gladia (servidor en la UE)** | WebSocket V2 en directo (UE) | 50 € de crédito gratuito (~73–130 horas) | Servidor en Europa y soporte fluido en varios idiomas |
| **Azure AI Speech** | Transmisión de audio en directo (selección de región) | 5 horas gratis al mes (plan F0) | Cuota gratuita que se renueva cada mes |
| **ElevenLabs Scribe** | WebSocket en tiempo real | 10 000 créditos al mes (~25–30 min/mes) | Consulta de créditos en tiempo real con un solo toque desde la aplicación |

<details>
<summary><b>🎚️ Ver perfiles de pronunciación y tolerancia</b></summary>
<br/>

| Perfil | Umbral de coincidencia | Omisión de palabras | ¿Para quién? |
| :--- | :---: | :---: | :--- |
| **Estándar** | Equilibrado (~80 %) | Protección de una sola palabra | Entornos de lectura claros y fluidos |
| **Adaptable** | Personalizado (65 % – 92 %) | 1 – 4 palabras (ajustable) | Para quienes desean configurar sus propios umbrales y retrasos |
| **Máximo apoyo** | Flexible | Hasta 4 palabras | Pronunciación difícil, sonido lejano o hablantes rápidos |

</details>

---

## 🧰 Pila tecnológica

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

## 📂 Estructura del proyecto

<details>
<summary><b>📁 Abrir todo el árbol de directorios y módulos</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # XcodeGen + xcodebuild: integración continua (CI) y generación de archivos .ipa sin firmar
│   └── codeql.yml                   # Análisis automático de seguridad estática
├── project.yml                      # Configuración de objetivos y compilación de XcodeGen
├── PDFTakip/
│   ├── App/                         # Punto de entrada de la aplicación (PDFTakipApp)
│   ├── Audio/                       # Procesamiento de voz de clase, STT de Apple, Deepgram y 6 servicios de STT en la nube, PiP
│   ├── Core/                        # Emparejador, normalización, OCR, extractor de PDF, IA, Keychain, seguimiento de cuotas
│   ├── Models/                      # AppSettings, WordToken, modelos de biblioteca y de sesión
│   ├── ViewModels/                  # ReaderViewModel y sus extensiones modulares
│   ├── Views/                       # Lector, Modo de Enfoque, Biblioteca, Libro de palabras, Ajustes
│   └── Resources/                   # Info.plist y PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # Paquete completo de 13 pruebas unitarias y de resistencia
└── PDFTakipUITests/                 # Pruebas de automatización de la interfaz
```

</details>

---

<a id="instalacion"></a>
## 🚀 Instalación y compilación

### Requisitos previos

- **macOS** y **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Inicio rápido

```bash
# 1. Clona el repositorio
git clone <repo-url>
cd PDFTakip

# 2. Crea el proyecto de Xcode
xcodegen generate

# 3. Ábrelo con Xcode y ejecútalo
open PDFTakip.xcodeproj
```

### Claves de nube opcionales y límite de gasto

Desde la aplicación, ve a **Ajustes → Conexiones, Claves y Demo**:

- Puedes abrir la página oficial de claves del motor de audio seleccionado con un solo toque y, mediante el botón **«Pegar»**, guardar la clave directamente en el **llavero de iOS (Keychain)** (en la pantalla solo se muestra el campo del motor seleccionado en ese momento).
- Puedes hacer un seguimiento del tiempo de uso en tiempo real, el coste estimado en dólares, la barra de cuota gratuita y el límite de aviso de gasto personalizado del motor en la nube seleccionado; además, puedes realizar una consulta de crédito en tiempo real para ElevenLabs.
- Con la **clave API opcional de Gemini**, puedes activar la explicación contextual de palabras y el aviso inteligente de turno.

> [!IMPORTANT]
> Las claves API nunca se escriben en el código fuente ni en el archivo `Info.plist`; solo se almacenan en el **llavero cifrado de iOS (Keychain)** del dispositivo.

### CI/CD (GitHub Actions)

El flujo de trabajo `.github/workflows/build-ios.yml` compila el proyecto con `XcodeGen` en cada paso de `push` y `pull_request`, verifica los paquetes de prueba y genera automáticamente el paquete `.ipa` sin firmar listo para su distribución.

---

<a id="pruebas"></a>
## 🧪 Pruebas y garantía de calidad

<details>
<summary><b>✅ 13 paquetes de pruebas unitarias + pruebas de interfaz de usuario</b></summary>
<br/>

| Categoría | Paquetes de pruebas |
| :--- | :--- |
| **Emparejamiento y lenguaje** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Seguimiento en tiempo real** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Sonido, red y resistencia** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests` |
| **Aplicación y persistencia** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests` |
| **Automatización de la interfaz** | `PDFTakipUITests` |

</details>

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

El estilo del código se mantiene mediante las reglas de `.swiftformat` y `.swiftlint.yml`; las comprobaciones de seguridad se ejecutan automáticamente a través de `codeql.yml`.

---

<a id="privacidad"></a>
## 🔒 Privacidad y seguridad

- **Cero información confidencial incrustada:** las claves se almacenan únicamente en el `Keychain` interno del dispositivo.
- **Arquitectura con prioridad offline:** el reconocimiento interno de Apple y el diccionario del sistema no requieren conexión a Internet.
- **Flujo de datos transparente:** la explicación de la palabra generada por la inteligencia artificial solo envía la palabra en cuestión y el contexto de la frase cuando el usuario la activa; la declaración `PrivacyInfo.xcprivacy` es completa.

---

<div align="center">

**t'Lectio** — *Escucha, sigue y evita que te pierdas tu turno.*

</div>

</details>
