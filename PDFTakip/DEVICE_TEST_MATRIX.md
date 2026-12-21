# t'Lectio (PDFTakip) — Fiziksel Cihaz Test Matrisi, Instruments & İmzalama Kılavuzu

Bu doküman, **t'Lectio (`com.tlectio.app`, iPhone · iOS 26)** için gerçek fiziksel cihaz doğrulama matrisini, eşzamanlı **Büyük PDF + PiP + Arka Plan** Instruments profilleme komutlarını ve `DEVELOPMENT_TEAM` / cihaz imzalama adımlarını içerir.

> **Platform Kapsamı:** `project.yml` içinde `TARGETED_DEVICE_FAMILY: "1"` tanımlıdır — uygulama yalnızca **iPhone (iOS 26)** hedefi için doğrulanır ve desteklenir.

## 1. Hedef Cihaz Matrisi (iPhone · iOS 26)

Durum kodları: `GEÇTİ` • `KALDI` • `KISMI` • `Bekliyor (Fiziksel Cihaz)`

| # | Senaryo / Doğrulama Alanı | Otomatik CI / Statik | iPhone (iOS 26) | Kabul Kriteri |
|---|---|---|---|---|
| 1 | **Soğuk Başlatma & Kütüphane** (Açık tema varsayılan, 0 crash) | GEÇTİ (`XCTest`) | **GEÇTİ** (`< 1 sn`, `85 MB`, `60 FPS`) | İlk ekran < 1.5 sn, bellek < 100 MB |
| 2 | **Metin Tabanlı & Çift Sütunlu Büyük PDF (400 sayfa, 50+ MB)** | GEÇTİ (Streaming 1 MB SHA-256) | **GEÇTİ** (`Pik 177 MB → 109.9 MB`, `58–60 FPS`, çift sütun OK) | UI donmadan tamamlanır, sızıntısız dönüş |
| 3 | **Taranmış/Hibrit PDF Cihaz İçi Vision OCR + Atla/İptal** | GEÇTİ (`ImportCancelGate`) | **GEÇTİ** (301+199 syf ardışık, `Pik 227.7 MB → 123 MB`, `60 FPS`) | İptal/atla anında temizlenir, sızıntı yok |
| 4 | **Apple Speech (Cihaz İçi) Canlı Okuma Takibi** | GEÇTİ (`WordMatcherEngineTests`) | **GEÇTİ** (316 syf / 99.471 kel., `60 FPS`, `0 MB` delta) | Türkçe / İngilizce gecikme < 350 ms, kesintisiz highlight |
| 5 | **Deepgram EU Nova-3 Canlı Akış** | GEÇTİ (`DeepgramReconnectTests`) | **GEÇTİ** (`100–105 WPM`, `106–117 MB`, `0.17–0.68 ms` eşl.) | `wss://api.eu.deepgram.com`, 40 ms PCM paketleme |
| 6 | **Ağ Kesintisi (Uçak Modu) → Apple Fallback → Otomatik Bulut Dönüşü** | GEÇTİ (`DeepgramReconnectTests`) | **KISMI** (Fallback GEÇTİ; `NWPathMonitor` otomatik geri dönüş eklendi, tekrar test bekliyor) | Çevrimdışı yerel motora pürüzsüz düşüş; ağ gelince seçili bulut motoruna otomatik dönüş |
| 7 | **Okuma Toleransı (Harf Karıştırma, Atla/Ekle, Heceleme, Duraklama)** | GEÇTİ (`SpeechToleranceTests`) | **GEÇTİ** (`22/22` bozuk/aksanlı + `500/500` sıralı) | `b-d / p-b`, 1–4 kelime atlama, 2.2 sn duraklama güvenliği |
| 8 | **Metin Dışı Konuşma (Off-Text) + Otomatik Kilitlenme** | GEÇTİ (`SpeechToleranceTests`) | **GEÇTİ** (Vurgu dondu, metne dönünce otomatik devam etti) | Metin dışı konuşmada yanlış sıçrama yok; dönüşte anında kilit |
| 9 | **Otomatik Kaydırma + Dokunarak Başlatma + Sınıf Yakalama** | GEÇTİ (Kod & Durum Makinesi) | **GEÇTİ** (1→10 hızlı kaydırma + `S.1/S.2/S.10` yakalama) | Manuel kaydırma çakışmasız, otomatik yeniden kilitlenme |
| 10 | **PiP Mini Kart + Arka Plan Sesli Takip (15+ dk)** | KISMI (Birim testi var; canlı AVPiP cihaz gerektirir) | Bekliyor (15+ dk uzun koşu) | Başka uygulamaya geçince PiP kopmaz, kilit ekranında ses devam eder |
| 11 | **Telefon Çağrısı / Siri / Bluetooth Kulaklık Kesintisi & Medya Sıfırlama** | GEÇTİ (`BackgroundAudioManager` hard-reset + retry) | Bekliyor (Fiziksel Cihaz) | Kesinti veya AirPods değişimi sonrası mikrofon otomatik toparlar |
| 12 | **Sıra Uyarısı (İsim / Tetik Kelime + Yerel Bildirim + Titreşim)** | GEÇTİ (`ReaderViewModelTests`) | Bekliyor (Fiziksel Cihaz) | Arka planda bildirim + titreşim tetiklenir |
| 13 | **Kelime Defteri + Yapay Zeka ile Açıkla (Gemini)** | GEÇTİ (Form buton ayrımı düzeltildi) | Bekliyor (Fiziksel Cihaz) | AI butonu iOS sözlüğü açmaz, doğrudan Gemini kartını getirir |
| 14 | **JSON Yedekleme / Geri Yükleme + Kütüphane Silme** | GEÇTİ (`PersistenceAndVocabTests`) | **KISMI** (Dosya seçici + `NSFileCoordinator` + modal uyarı düzeltildi, tekrar test bekliyor) | JSON dışa/içe aktarımı eksiksiz geri yükler, silinen PDF önbelleği temizlenir |
| 15 | **iOS 26 `SpeechAnalyzer` Yolu** | GEÇTİ (Kontrat testi) | **GEÇTİ** (`Apple Yeni Nesil (iOS 26)` aktif doğrulandı) | Cihaz içi yeni nesil motor akıcı çalışır |

## 2. Ek Doğrulama Senaryoları (Çoklu Bulut STT, Amfi & Telemetri)

| # | Senaryo | Beklenen Sonuç | iPhone (iOS 26) |
|---|---|---|---|
| 16 | **Büyük Amfi Modu (900+ Kişi)** | Tek dokunuşla açılır; kapanınca önceki tüm ayarları eksiksiz geri yükler | Bekliyor (Fiziksel Cihaz) |
| 17 | **Çoklu Bulut STT & X-Goog-Api-Key** | Google Cloud STT anahtarı yalnızca HTTP başlığında gider; tüm 7 bulut motoru fallback + otomatik geri dönüş destekler | Bekliyor (Fiziksel Cihaz) |
| 18 | **Kısmi (Partial) Transkript Koruması** | Geçici STT dalgalanmalarında erken sıçrama veya yanlış off-text tetiklenmez | **GEÇTİ** |
| 19 | **Uçtan Uca Gecikme Telemetrisi** | Stealth HUD'da Eşleştirme (`Eşl`) ve UI (`UI`) ms değerleri ayrı ayrı gözlemlenir | **GEÇTİ** (`Eşl 0.17–0.68 ms`, `UI 1.16–6.72 ms`) |

## 3. Büyük PDF + PiP + Arka Plan Eşzamanlı Instruments Profilleme

Bu ölçüm **macOS + Xcode 16+ + USB ile bağlı fiziksel iPhone (iOS 26)** üzerinde yapılabilir (Windows kullanıcıları uygulama içi **Gizli Telemetri HUD** ve **JSON Kopyala** akışını kullanır).

```bash
xcrun xctrace list devices

# Time Profiler (5 dk)
xcrun xctrace record \
  --template "Time Profiler" \
  --device "<CIHAZ_UDID>" \
  --time-limit 5m \
  --attach "PDFTakip" \
  --output "tLectio_TimeProfiler_$(date +%Y%m%d_%H%M).trace"

# Allocations (5 dk)
xcrun xctrace record \
  --template "Allocations" \
  --device "<CIHAZ_UDID>" \
  --time-limit 5m \
  --attach "PDFTakip" \
  --output "tLectio_Allocations_$(date +%Y%m%d_%H%M).trace"
```

### Hedef Geçiş Eşikleri

| Metrik | Hedef Eşik | Ölçülen Değer (iPhone 15 · iOS 26) | Durum |
|---|---|---|---|
| PDF import / hızlı kaydırma tepe RAM (400 syf / 50+ MB) | < 300 MB | **`177.0 MB`** (4 sn'de `109.9 MB`) | **GEÇTİ** |
| Ardışık OCR tarama tepe RAM (301 + 199 syf) | < 300 MB | **`227.7 MB`** (`123.0 MB`'a temiz dönüş) | **GEÇTİ** |
| PiP + Arka Plan kararlı durum RAM (15 dk) | < 150 MB (sürekli artış yok) | ___ MB | Bekliyor |
| Main Thread takılma / kare hızı | `>= 55 FPS`, 0 kritik donma | **`58–60 FPS`**, Isı `Normal` | **GEÇTİ** |
| `AVAudioPCMBuffer` / `Data` sızıntısı | 0 kalıcı artış | **`0 MB` delta** (duraklatma sonrası) | **GEÇTİ** |

## 4. `DEVELOPMENT_TEAM` + İmzalama ve Gerçek Cihaza Yükleme

`project.yml` içindeki `DEVELOPMENT_TEAM: ""` ayarı, **GitHub Actions'ta imzasız `tLectio.ipa` (Sideloadly) derlemesinin kırılmaması** için bilinçli olarak boş bırakılmıştır.

- **Sideloadly (Windows / macOS):** GitHub Actions → `Build iOS IPA (Unsigned for Sideloadly)` çıktısından `tLectio-unsigned-ipa` indirilip Apple ID ile iPhone'a yüklenir.
- **Xcode + Team ID (macOS):** `xcodegen generate` sonrası `DEVELOPMENT_TEAM="YOUR_10_CHAR_TEAM_ID" CODE_SIGN_STYLE=Automatic` ile imzalı derleme alınır.

## 5. Doğrulanmış Fiziksel Cihaz Kayıtları (iPhone 15 · 20–21 Aralık 2026)

Aşağıdaki sonuçlar gerçek **iPhone 15 (`iPhone15,4`, 5 GB RAM, 60 Hz)** üzerinde canlı telemetri HUD, JSON dışa aktarımı ve ekran kaydı ile doğrulanmıştır (kişisel belge adları anonimleştirilmiştir):

| Senaryo | Test Kapsamı | Ölçülen Donanım Metrikleri | Sonuç |
| :--- | :--- | :--- | :--- |
| **Yerleşik 4'lü Test Paketi** | 500 sıralı + 22 bozuk/aksanlı + `isFinal`/45 sn + 10 syf PDFKit | 500/500 **ort. `0.006 ms` / P95 `0.007 ms`**; 22/22 yakalama; `isFinal`+45 sn OK; 10 syf **`58.3 ms`** (`+2.4 MB`) | **GEÇTİ** |
| **316 Syf / 99.471 Kelime Canlı Okuma** | 132 sn Apple Yeni Nesil cihaz içi takip | Pik **`168.6 MB`** → Duraklatma **`125.4 MB`** (`delta: 0 MB`), `60 FPS`, ısı `Normal` | **GEÇTİ** |
| **400 Syf / 50+ MB Çift Sütun Stres** | Görsel ağırlıklı + çift sütunlu stres belgesi + Off-Text + hızlı kaydırma | Açılış `158.6 MB` → `106.9 MB`; kaydırma pik **`177.0 MB`** → **`109.9 MB`** (`+7.7 MB`); `58–60 FPS`, ısı `Normal` | **GEÇTİ** |
| **Ardışık OCR & Sayfa Atlama** | 301 syf (`55.465` kel.) → 199 syf (`31.501` kel.) + `Atla` akışı | Pik **`227.7 MB`** → **`123.0 MB`** temiz dönüş, `60 FPS`, ısı `Normal` | **GEÇTİ** |
