&lt;div align=&quot;center&quot;&gt;

&lt;picture&gt;
  &lt;source media=&quot;(prefers-color-scheme: dark)&quot; srcset=&quot;.github/assets/hero-dark.png&quot;&gt;
  &lt;source media=&quot;(prefers-color-scheme: light)&quot; srcset=&quot;.github/assets/hero-light.png&quot;&gt;
  &lt;img alt=&quot;t&#39;Lectio — Gerçek Zamanlı Sesle PDF Takip Asistanı&quot; src=&quot;.github/assets/hero-dark.png&quot; width=&quot;100%&quot;&gt;
&lt;/picture&gt;

<br/>

<br/>

**&lt;img src=&quot;.github/assets/flag-tr.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;TR&quot;&gt; Türkçe** &nbsp;·&nbsp; **[&lt;img src=&quot;.github/assets/flag-gb.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;EN&quot;&gt; English](README.en.md)** &nbsp;·&nbsp; **[&lt;img src=&quot;.github/assets/flag-es.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;ES&quot;&gt; Español](README.es.md)**

<br/>

[iOS](https://www.google.com/search?q=https%3A%2F%2Fdeveloper.apple.com%2Fios%2F)
[Swift](https://www.google.com/search?q=https%3A%2F%2Fswift.org)
[SwiftUI](https://www.google.com/search?q=https%3A%2F%2Fdeveloper.apple.com%2Fxcode%2Fswiftui%2F)
[](#karsilastirma)
[AI](https://www.google.com/search?q=https%3A%2F%2Fai.google.dev)
[CI](https://www.google.com/search?q=.github%2Fworkflows%2Fbuild-ios.yml)
[License: MIT](https://www.google.com/search?q=LICENSE)

<br/>

**[Özellikler](#ozellikler)** &nbsp;·&nbsp;
**[Nasıl Çalışır?](#mimari)** &nbsp;·&nbsp;
**[Motor & Profiller](#karsilastirma)** &nbsp;·&nbsp;
**[Kurulum](#kurulum)** &nbsp;·&nbsp;
**[Testler](#testler)** &nbsp;·&nbsp;
**[Gizlilik](#gizlilik)**

&lt;/div&gt;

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

&lt;a id=&quot;ozellikler&quot;&gt;&lt;/a&gt;
## ✨ Öne Çıkan Özellikler

&lt;table&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎯 Gerçek Zamanlı PDF Takibi&lt;/h3&gt;
      Konuşulan kelimeyi PDF sayfasında anlık vurgular, sayfayı akıcı şekilde aşağı kaydırır ve satır/bölge yakınlaştırmasıyla göz yorgunluğunu azaltır.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎙️ 9 Ses Motoru &amp;amp; Harcama Limiti&lt;/h3&gt;
      &lt;b&gt;Apple (Cihaz İçi)&lt;/b&gt; ile &lt;b&gt;Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure ve ElevenLabs&lt;/b&gt; arasında geçiş; seçili motora özel anahtar ekranı ve canlı kota/harcama takibi.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🏛️ Büyük Amfi Modu (Uzak Ses Profili)&lt;/h3&gt;
      Diğer ayarlarından bağımsız özel mod: yüksek tavanlı, yankılı salonlar için uzak ses profili, 10 saniyelik tetik tamponu ve kapatınca eski ayarlara otomatik dönüş.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🔔 Akıllı Sıra Uyarısı&lt;/h3&gt;
      Adın veya belirlediğin tetik kelimeler hem PDF metninde hem de PDF dışı konuşmalarda duyulduğunda anlık titreşim, bildirim ve isteğe bağlı Gemini bağlam desteği verir.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎚️ Özelleştirilebilir Tolerans&lt;/h3&gt;
      Harf karışıklığı, fonetik telaffuz desteği, kelime atlama koruması, &lt;b&gt;Eşleşme Eşiği&lt;/b&gt; ve &lt;b&gt;PDF Dışı Konuşma Gecikmesi&lt;/b&gt; çubuklarıyla her konuşmacıya uyum sağlar.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;✨ Yapay Zekâ Kelime Anlamı&lt;/h3&gt;
      Dokunulan kelimenin cümle bağlamına göre anlamını, kullanımını ve eş anlamlılarını kartta sunar; tek dokunuşla &lt;b&gt;Kelime Defteri&lt;/b&gt;ne kaydeder.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;📖 Odak Modu &amp;amp; Tema Stüdyosu&lt;/h3&gt;
      Dikkat dağıtmayan tipografi odaklı okuma akışı, görsel önizlemeli &lt;b&gt;Açık / Sepya / Koyu&lt;/b&gt; okuma ve kütüphane temaları ile yerleşik &lt;b&gt;Kullanım Rehberi&lt;/b&gt;.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;📊 t&#39;Lectio Intelligence &amp;amp; Yedekleme&lt;/h3&gt;
      Okuma hızı (WPM), oturum güven oranı, atlanan kelimeler, kalıcı okuma geçmişi ve tüm veriler için tek dosyalık &lt;b&gt;JSON yedekleme / geri yükleme&lt;/b&gt;.
    &lt;/td&gt;
  &lt;/tr&gt;
&lt;/table&gt;

---

&lt;a id=&quot;mimari&quot;&gt;&lt;/a&gt;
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

&lt;a id=&quot;karsilastirma&quot;&gt;&lt;/a&gt;
## ⚙️ Ses Motorları ve Tolerans Profilleri

| Ses Motoru | Çalışma Biçimi | API Anahtarı | Öne Çıkan Avantaj |
| :--- | :--- | :---: | :--- |
| **Apple Yeni Nesil / Klasik** | Cihaz içi (Klasik: yerel destek yoksa Apple Bulut, 45 sn rotasyon) | Gerekmez | Sıfır kurulum, varsayılan gizlilik |
| **Deepgram Nova-3** | Gerçek zamanlı WebSocket | Gerekli | Düşük gecikme, anahtar kelime (`keyterm`) desteği |
| **Speechmatics** | Gerçek zamanlı WebSocket (AB) | Gerekli | Güçlü aksan ve gürültülü ortam doğruluğu |
| **AssemblyAI (3.7 Realtime)** | Gerçek zamanlı WebSocket | Gerekli | Hızlı canlı akış entegrasyonu |
| **Google Cloud STT** | Canlı ses akışı (`X-Goog-Api-Key`) | Gerekli | Geniş dil kapsamı ve Google Cloud entegrasyonu |
| **Gladia (AB Sunucu)** | Canlı V2 WebSocket (AB) | Gerekli | Avrupa sunucusu ve çok dilli akış |
| **Azure AI Speech** | Canlı ses akışı (Bölge seçmeli) | Gerekli | Bölge seçimi ve kurumsal dil desteği |
| **ElevenLabs Scribe** | Gerçek zamanlı WebSocket | Gerekli | Uygulama içi canlı kredi sorgulama |

> **Fiyat ve Kota Notu (Son kontrol: 23 Aralık 2026):** Sağlayıcıların ücretsiz kredileri ve saatlik tarifeleri dönemsel olarak değişebildiği için ayrıntılı maliyet karşılaştırması [GitHub Wiki — Ses Motorları ve Maliyet Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Ses-Motorlari-ve-Maliyet-Analizi) sayfasında tutulmaktadır (Wiki: 30 sayfa — 10 TR / 10 EN / 10 ES).

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;🎚️ Telaffuz ve Tolerans Profillerini Görüntüle&lt;/b&gt;&lt;/summary&gt;
<br/>

| Profil | Eşleşme Eşiği | Kelime Atlama | Kimler İçin? |
| :--- | :---: | :---: | :--- |
| **Standart** | Dengeli (~%80) | Tek kelime koruma | Net ve akıcı okuma ortamları |
| **Uyarlanabilir** | Özel (%65 – %92) | 1 – 4 kelime (ayarlanabilir) | Kendi eşik ve gecikme ayarını yapmak isteyenler |
| **Maksimum Destek** | Esnek | 4 kelimeye kadar | Zorlu telaffuz, uzak ses veya hızlı konuşmacılar |

&lt;/details&gt;

---

## 🧰 Teknoloji Yığını

&lt;div align=&quot;center&quot;&gt;











&lt;/div&gt;

---

## 📂 Proje Yapısı

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;📁 Tüm dizin ve modül ağacını aç&lt;/b&gt;&lt;/summary&gt;

```text
t-Lectio/
├── .github/
│   ├── workflows/
│   │   ├── build-ios.yml            # XcodeGen + xcodebuild CI, PDFTakipTests ve imzasız .ipa üretimi
│   │   └── codeql.yml               # Haftalık (Pazar 03:00 UTC) + manuel statik güvenlik analizi
│   └── ISSUE_TEMPLATE/              # Hata bildirimi, özellik isteği ve PR şablonları
├── project.yml                      # XcodeGen hedef ve derleme yapılandırması
├── LICENSE                          # MIT Lisansı
├── SECURITY.md                      # Güvenlik politikası (1.0.x ön sürüm)
├── CONTRIBUTING.md                  # Katkı ve geliştirici rehberi
├── DEVICE_TEST_MATRIX.md            # Fiziksel cihaz test matrisi (iPhone 15 · iOS 27.0)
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

&lt;/details&gt;

---

&lt;a id=&quot;kurulum&quot;&gt;&lt;/a&gt;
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

`.github/workflows/build-ios.yml` iş akışı `main`/`master` dallarına yapılan kod `push`, `pull_request` ve `v*` etiketlerinde (`**.md`, `LICENSE` ve `.gitignore` değişiklikleri `paths-ignore` ile hariç tutulur) projeyi `XcodeGen 2.42.0` ile üretir, `PDFTakipTests` paketini çalıştırır ve imzasız `tLectio.ipa` + `.sha256` çıktısını oluşturur. `.github/workflows/codeql.yml` ise haftalık Pazar 03:00 UTC ve manuel tetikleme ile çalışır.

---

&lt;a id=&quot;testler&quot;&gt;&lt;/a&gt;
## 🧪 Test ve Kalite Güvencesi

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;✅ 15 Birim Test Paketi + UI Testleri&lt;/b&gt;&lt;/summary&gt;
<br/>

| Kategori | Test Paketleri |
| :--- | :--- |
| **Eşleştirme & Dil** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Gerçek Zamanlı Takip** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Ses, Ağ & Dayanıklılık** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests`, `PartialGuardAndCloudSTTTests` |
| **Uygulama & Kalıcılık** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests`, `PDFExtractorTests` |
| **Arayüz Otomasyonu** | `PDFTakipUITests` |

&lt;/details&gt;

### Fiziksel Cihaz Doğrulaması (iPhone 15 · iOS 27.0 — 22 Aralık 2026)

Gerçek **iPhone 15 (`iPhone15,4`)** üzerinde **18/19 senaryo GEÇTİ, 1 senaryo KISMI** (ayrıntılar: [DEVICE\_TEST\_MATRIX.md](https://www.google.com/search?q=DEVICE_TEST_MATRIX.md)):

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

&lt;a id=&quot;gizlilik&quot;&gt;&lt;/a&gt;
## 🔒 Gizlilik ve Güvenlik

- **Sıfır Gömülü Gizli Bilgi:** Anahtarlar yalnızca cihaz içi `Keychain` üzerinde tutulur.
- **Çevrimdışı Öncelikli Mimari:** Apple Cihaz İçi Tanıma ve sistem sözlüğü internet bağlantısı gerektirmez.
- **Şeffaf Veri Akışı (Bulut STT ve AI Ayrımı):** PDF dosyaları ve Vision OCR tamamen cihaz içinde işlenir. İsteğe bağlı bir bulut konuşma tanıma motoru (Deepgram, Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech veya ElevenLabs) seçildiğinde, canlı mikrofon sesi kullanıcının kendi API anahtarıyla doğrudan seçili üçüncü taraf STT sağlayıcısına aktarılır. Yapay zekâ kelime açıklaması ise yalnızca kullanıcı tetiklediğinde ilgili kelime ve cümle bağlamını gönderir. `PrivacyInfo.xcprivacy` manifesti projeye dahildir.

---

&lt;div align=&quot;center&quot;&gt;

**t'Lectio** — *Dinler, takip eder, sıranı kaçırmanı önler.* · [MIT Lisansı](https://www.google.com/search?q=LICENSE) · [GitHub Wiki (30 Sayfa)](https://github.com/thunderfwq-netizen/t-Lectio/wiki)

&lt;/div&gt;
