<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./.github/assets/hero-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="./.github/assets/hero-light.png">
  <img alt="t'Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı" src="./.github/assets/hero-dark.png" width="100%">
</picture>

<br/>
<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%20Deepgram-0EA5E9?style=for-the-badge)](https://deepgram.com)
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
> **Sıfır kurulumla çevrimdışı başla:** `t'Lectio`, Apple Cihaz İçi Ses Tanıma ve yerleşik iOS sözlüğü sayesinde hiçbir API anahtarı olmadan doğrudan çalışır. Bulut hassasiyeti veya yapay zekâ kelime açıklaması istediğinde Deepgram ve Gemini anahtarlarını uygulama içinden güvenle ekleyebilirsin.

## 🎯 Neden t'Lectio?

Derslerde, seminerlerde veya uzun PDF okumalarında konuşmacıyı yakalamak, gözünü metinden ayırdığında kaldığın satırı tekrar bulmak ve sıran geldiğinde kaçırmamak için tasarlandı:

- **Milisaniye düzeyinde görsel takip:** `PDFKit` üzerinde sıfır annotation yüküyle çalışan özel `CALayer` vurgu katmanı ve 3 saniyelik manuel kaydırma koruması.
- **Metin dışı konuşmaya dayanıklı:** Konuşmacı PDF dışına çıkıp açıklama yaptığında takibi bozmaz, bekler ve metne döndüğünde otomatik kilitlenir.
- **Taranmış PDF'lerde bile tam destek:** Metin katmanı olmayan belgeleri termal ve pil durumuna duyarlı **Vision OCR** motoruyla anında aranabilir hale getirir.
- **Başka uygulamadayken bile seninle:** Arka planda yüzen **Küçük Kart** ile akışı gör, adın veya tetik kelimen duyulduğunda titreşim ve bildirimle tek dokunuşta metne dön.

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
      <h3>🎙️ Çift Ses Motoru &amp; Sınıf Modu</h3>
      <b>Apple Speech / SpeechAnalyzer</b> (cihaz içi) ile <b>Deepgram WebSocket</b> arasında anında geçiş; arka sıralar için uzak ses kazancı ve donanımsal gürültü bastırma.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Özelleştirilebilir Tolerans</h3>
      Harf karışıklığı, fonetik telaffuz desteği, kelime atlama koruması, <b>Eşleşme Eşiği</b> ve <b>PDF Dışı Konuşma Gecikmesi</b> kontrolleriyle her konuşmacıya uyum sağlar.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Akıllı Sıra Uyarısı</h3>
      Adın veya belirlediğin tetik kelimeler hem PDF metninde hem de PDF dışı konuşmalarda duyulduğunda anlık titreşim, bildirim ve isteğe bağlı Gemini bağlam desteği verir.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🪟 Arka Plan Küçük Kart (PiP)</h3>
      Başka uygulamalarda gezinirken ekranda yüzen şık takip kartı; tema ve düzen seçenekleriyle dikkati dağıtmadan akışı korur.
    </td>
    <td width="50%" valign="top">
      <h3>✨ Yapay Zekâ Kelime Anlamı</h3>
      Dokunulan kelimenin cümle bağlamına göre anlamını, kullanımını ve eş anlamlılarını soft-endüstriyel kartta sunar; tek dokunuşla <b>Kelime Defteri</b>ne kaydeder.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Odak Modu &amp; Tema Kartları</h3>
      Dikkat dağıtmayan tipografi odaklı okuma akışı, görsel önizlemeli <b>Açık / Sepya / Koyu</b> okuma ve kütüphane temaları ile yerleşik <b>Ayarlar Rehberi</b>.
    </td>
    <td width="50%" valign="top">
      <h3>📊 Öğrenme Zekâsı &amp; Yedekleme</h3>
      Okuma hızı (WPM), oturum güven oranı, atlanan kelimeler, kalıcı okuma geçmişi ve tüm veriler için tek dosyalık <b>JSON yedekleme / geri yükleme</b>.
    </td>
  </tr>
</table>

---

<a id="mimari"></a>
## 🧭 Sistem Mimarisi

```mermaid
flowchart LR
    A["🎙️ Mikrofon / Sınıf Sesi"] --> B["ClassroomAudioProcessor<br/>Kazanç & Gürültü Bastırma"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>Cihaz İçi"]
    C --> D2["Deepgram WebSocket<br/>Bulut Akışı"]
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
## ⚙️ Motor ve Tolerans Karşılaştırması

<table>
  <thead>
    <tr>
      <th>Ses Motoru</th>
      <th>Çalışma Biçimi</th>
      <th>İnternet Gereksinimi</th>
      <th>Önerilen Senaryo</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><b>Apple Cihaz İçi</b></td>
      <td>Tamamen iPhone üzerinde</td>
      <td>Gerekmez</td>
      <td>Çevrimdışı dersler, sıfır API kurulumu, maksimum gizlilik</td>
    </tr>
    <tr>
      <td><b>Deepgram WebSocket</b></td>
      <td>Gerçek zamanlı bulut akışı</td>
      <td>Gerekli</td>
      <td>Gürültülü amfiler, hızlı konuşmacılar, en yüksek doğruluk</td>
    </tr>
  </tbody>
</table>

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
![Deepgram](https://img.shields.io/badge/Deepgram_WS-13EF93?style=flat-square&logoColor=black)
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
│   ├── Audio/                       # Sınıf sesi işleme, Apple STT, Deepgram WS, PiP
│   ├── Core/                        # Eşleştirici, normalizasyon, OCR, PDF çıkarıcı, AI, Keychain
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

### İsteğe Bağlı Bulut Anahtarları

Uygulama içinden **Ayarlar → Gelişmiş Ayarlar** ekranına giderek anahtarlarını ekleyebilirsin:

- **Deepgram API Anahtarı** — Bulut tabanlı gerçek zamanlı konuşma tanıma için
- **Gemini API Anahtarı** — Bağlama göre kelime anlamı açıklaması ve akıllı sıra uyarısı desteği için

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
xcodebuild test   -project PDFTakip.xcodeproj   -scheme PDFTakip   -destination 'platform=iOS Simulator,name=iPhone 16'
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
