# t'Lectio (PDFTakip) — Fiziksel Cihaz Test Matrisi, Instruments & İmzalama Kılavuzu

Bu doküman, **t'Lectio (`com.tlectio.app`, iOS 18.0+)** için gerçek fiziksel cihaz doğrulama matrisini, eşzamanlı **Büyük PDF + PiP + Arka Plan** Instruments profilleme komutlarını ve `DEVELOPMENT_TEAM` / cihaz imzalama adımlarını içerir.

> **Önemli Platform Notu:** `project.yml` içinde `TARGETED_DEVICE_FAMILY: "1"` tanımlıdır (iPhone odaklı). iPad cihazlarda uygulama şu an iPhone uyumluluk modunda açılır; tam ekran yerel iPad düzeni istenirse `project.yml` içinde `TARGETED_DEVICE_FAMILY: "1,2"` yapılıp iPad Split View / Slide Over düzeni ayrıca doğrulanmalıdır.

---

## 1. Hedef Cihaz Matrisi (Doldurulacak Fiziksel Koşu Tablosu)

Durum kodları: `GEÇTİ` • `KALDI` • `KISMI` • `Bekliyor (Fiziksel Cihaz)`

| # | Senaryo / Doğrulama Alanı | Otomatik CI / Statik | iPhone iOS 18 | iPhone iOS 26 | iPhone iOS 18 | iPad (iPadOS 16–18) | Kabul Kriteri |
|---|---|---|---|---|---|---|---|
| 1 | **Soğuk Başlatma & Kütüphane** (Açık tema varsayılan, 0 crash) | GEÇTİ (`XCTest`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | İlk ekran < 1.5 sn, bellek < 45 MB |
| 2 | **Metin Tabanlı PDF İçe Aktarma (100+ sayfa)** | GEÇTİ (Streaming 1 MB SHA-256) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | UI donmadan tamamlanır, tepe RAM < 150 MB |
| 3 | **Taranmış PDF Cihaz İçi Vision OCR + İptal** | GEÇTİ (`ImportCancelGate`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | İptal anında arka plan işini durdurur, önbellek ≤ 40 MB |
| 4 | **Apple Speech (Cihaz İçi) Canlı Okuma Takibi** | GEÇTİ (`WordMatcherEngineTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Türkçe / İngilizce gecikme < 350 ms, kesintisiz highlight |
| 5 | **Deepgram EU Nova-3 Canlı Akış** | GEÇTİ (`DeepgramReconnectTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | `wss://api.eu.deepgram.com`, 40 ms PCM paketleme |
| 6 | **Ağ Kesintisi (Uçak Modu) → Reconnect → Apple Fallback** | GEÇTİ (`DeepgramReconnectTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Çevrimdışı 1 deneme (1.2 sn) sonrası yerel motora pürüzsüz geçiş; ağ gelince anında toparlama |
| 7 | **Okuma Toleransı (Harf Karıştırma, Atla/Ekle, Heceleme, Duraklama)** | GEÇTİ (`SpeechToleranceTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | `b-d / p-b`, 1–4 kelime atlama, 2.2 sn duraklama güvenliği |
| 8 | **Metin Dışı Konuşma + 3 sn Geçici Banner Sıfırlama** | GEÇTİ (`SpeechToleranceTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | 4 sn sonra metin dışı uyarısı; metne dönünce 3 sn sonra `"Dinleniyor..."` |
| 9 | **Otomatik Kaydırma + Yakınlaştırma Kapsülü + Manuel Sürükleme** | GEÇTİ (Kod & Durum Makinesi) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Manuel dokunuş sonrası 3 sn kaydırma duraksaması, `+ / % / - / Sıfırla` |
| 10 | **PiP Mini Kart + Arka Plan Sesli Takip (15+ dk)** | KISMI (Birim testi var; canlı AVPiP cihaz gerektirir) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Başka uygulamaya geçince PiP kopmaz, kilit ekranında ses devam eder |
| 11 | **Telefon Çağrısı / Siri / Bluetooth Kulaklık Kesintisi** | KISMI (Audio session handler mevcut) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Kesinti bitince mikrofon oturumu otomatik toparlar |
| 12 | **Sıra Uyarısı (İsim / Tetik Kelime + Yerel Bildirim + Titreşim)** | GEÇTİ (`ReaderViewModelTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Arka planda bildirim + titreşim tetiklenir |
| 13 | **Kelime Defteri + Yapay Zeka ile Açıkla (Gemini)** | GEÇTİ (Form buton ayrımı düzeltildi) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | AI butonu iOS sözlüğü açmaz, doğrudan Gemini kartını getirir |
| 14 | **JSON Yedekleme / Geri Yükleme + Kütüphane Silme** | GEÇTİ (`PersistenceAndVocabTests`) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Bekliyor (Fiziksel Cihaz) | Silinen PDF'in OCR önbelleği diskten temizlenir |
| 15 | **iOS 26+ `SpeechAnalyzer` Yolu (İsteğe Bağlı)** | GEÇTİ (Kontrat testi) | N/A | N/A | N/A (iOS 26+ cihazda test) | N/A | iOS 16–18 cihazlarda `SFSpeechRecognizer` fallback hatasız çalışır |

---

## 2. Büyük PDF + PiP + Arka Plan Eşzamanlı Instruments Profilleme

Bu ölçüm **macOS + Xcode 16+ + USB ile bağlı fiziksel iPhone** üzerinde yapılmalıdır (Linux/CI simülatöründe gerçek PiP ve bellek baskısı ölçülemez).

### Hazırlık
1. 150+ sayfalık (~40–80 MB) bir PDF'i t'Lectio kütüphanesine aktarın.
2. Sesli takibi başlatın (Apple Speech veya Deepgram), **PiP Mini Kartı** açın ve uygulamayı arka plana atıp 5 dakika boyunca yüksek sesli metin okutun.

### Komut Satırı (`xctrace`) ile Kayıt

Cihaz UDID'sini bulun:
```bash
xcrun xctrace list devices
```

**1) Time Profiler (CPU & Ana İş Parçacığı Takılma Analizi — 5 dk):**
```bash
xcrun xctrace record \
  --template "Time Profiler" \
  --device "<CIHAZ_UDID>" \
  --time-limit 5m \
  --attach "PDFTakip" \
  --output "tLectio_TimeProfiler_$(date +%Y%m%d_%H%M).trace"
```

**2) Allocations (Bellek Tavanı & Sızıntı Analizi — 5 dk):**
```bash
xcrun xctrace record \
  --template "Allocations" \
  --device "<CIHAZ_UDID>" \
  --time-limit 5m \
  --attach "PDFTakip" \
  --output "tLectio_Allocations_$(date +%Y%m%d_%H%M).trace"
```

### Hedef Geçiş Eşikleri

| Metrik | Hedef Eşik | Ölçülen Değer (Doldurun) | Durum |
|---|---|---|---|
| PDF import anlık tepe RAM (50+ MB PDF) | < 150 MB | ___ MB | Bekliyor |
| PiP + Arka Plan kararlı durum RAM (5 dk) | < 110 MB (sürekli artış yok) | ___ MB | Bekliyor |
| Arka Plan ortalama CPU kullanımı | < %15 | ___ % | Bekliyor |
| Main Thread takılma (Hitch > 16.6 ms) | 0 kritik donma | ___ adet | Bekliyor |
| `AVAudioPCMBuffer` / `Data` sızıntısı | 0 kalıcı artış | ___ | Bekliyor |

---

## 3. `DEVELOPMENT_TEAM` + İmzalama ve Gerçek Cihaza Yükleme

`project.yml` içindeki `DEVELOPMENT_TEAM: ""` ayarı, **GitHub Actions'ta imzasız `tLectio.ipa` (Sideloadly) derlemesinin kırılmaması** için bilinçli olarak boş bırakılmıştır.

### Seçenek A — Sideloadly ile Yükleme (Apple Developer Üyeliği Gerektirmez)
1. GitHub Actions → `Build iOS IPA (Unsigned for Sideloadly)` iş akışından `tLectio-unsigned-ipa` çıktısını indirin.
2. Sideloadly'de Apple ID ile imzalayıp USB üzerinden iPhone'a yükleyin.
3. iPhone'da **Ayarlar → Genel → VPN ve Aygıt Yönetimi** altından geliştirici profiline güvenin.

### Seçenek B — Xcode + `DEVELOPMENT_TEAM` ile Doğrudan Cihaza Yükleme (Önerilen — Instruments & Debug İçin)
`project.yml` dosyasını kalıcı olarak bozmadan komut satırından kendi Takım Kimliğinizle (10 karakterlik Team ID) proje oluşturup derleyebilirsiniz:

```bash
# 1. Xcode projesini üret
xcodegen generate

# 2. Team ID ile doğrudan bağlı cihaza imzalı derleme (örnek)
xcodebuild \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -configuration Debug \
  -destination "generic/platform=iOS" \
  DEVELOPMENT_TEAM="YOUR_10_CHAR_TEAM_ID" \
  CODE_SIGN_STYLE=Automatic \
  PRODUCT_BUNDLE_IDENTIFIER="com.tlectio.app.dev" \
  build
```

> **Not:** Ücretsiz Apple ID (Personal Team) kullanıyorsanız `com.tlectio.app` başka hesapta kayıtlıysa `PRODUCT_BUNDLE_IDENTIFIER` değerini benzersiz bir kimlikle (ör. `com.<adiniz>.tlectio`) geçersiz kılın ve Xcode → **Signing & Capabilities** sekmesinden `Automatically manage signing` kutusunu işaretleyin.

## Ek Doğrulama Senaryoları (Çoklu Bulut STT & Amfi)

| # | Senaryo | Beklenen Sonuç | iPhone iOS 18 | iPhone iOS 26 |
|---|---------|----------------|---------------|---------------|
| 16 | Büyük Amfi Modu (900+ Kişi) | Tek dokunuşla açılır; kapanınca önceki tüm ayarları eksiksiz geri yükler | [ ] | [ ] |
| 17 | Çoklu Bulut STT & X-Goog-Api-Key | Google Cloud STT anahtarı yalnızca HTTP başlığında gider; tüm 7 bulut motoru fallback destekler | [ ] | [ ] |
| 18 | Kısmi (Partial) Transkript Koruması | Geçici STT dalgalanmalarında erken sıçrama veya yanlış off-text tetiklenmez | [ ] | [ ] |
| 19 | Uçtan Uca Gecikme Telemetrisi | Stealth HUD'da Eşleştirme (`Eşl`) ve UI (`UI`) ms değerleri ayrı ayrı gözlemlenir | [ ] | [ ] |

## Doğrulanmış İlk Fiziksel Cihaz Kaydı (20 Aralık 2026)

- **Cihaz:** iPhone 15 (`iPhone15,4`, iOS 27.0, 5 GB RAM, 60 Hz)
- **500 Kelime Eşleştirme:** `500/500`, Ort `0,011 ms`, P95 `0,015 ms`
- **22 Bozuk/Aksanlı/TR-EN:** `22/22` (Maksimum Tolerans)
- **`isFinal` & 45 sn Sessizlik:** Geçti
- **10 Sayfa PDFKit:** `1.440 kelime`, `64,7 ms`, `+1,2 MB`
- **316 Sayfa / 99.471 Kelime Canlı Okuma (132 sn, Apple Cihaz İçi):** Pik `168,6 MB` → Duraklatma `125,4 MB` (`delta: 0 MB`), `60 FPS`, Isı `Normal`
