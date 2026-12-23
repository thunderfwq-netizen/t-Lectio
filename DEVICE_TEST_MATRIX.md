# t'Lectio (PDFTakip) — Fiziksel Cihaz Test Matrisi, Instruments & İmzalama Kılavuzu

Bu doküman, **t'Lectio (`com.tlectio.app`)** için gerçek fiziksel cihaz doğrulama matrisini, **Büyük PDF + PiP + Arka Plan** profilleme eşiklerini ve `DEVELOPMENT_TEAM` / cihaz imzalama adımlarını içerir.

> **Platform Kapsamı:** `project.yml` içinde `TARGETED_DEVICE_FAMILY: "1"` ve `IPHONEOS_DEPLOYMENT_TARGET: "18.0"` tanımlıdır — uygulama yalnızca **iPhone (iOS 18.0+)** için desteklenir. Aşağıdaki fiziksel cihaz kayıtları **iPhone 15 (`iPhone15,4`) · iOS 27.0** üzerinde doğrulanmıştır.

## Ölçüm Metodolojisi, Kapsam ve Kanıt Durumu

- **Cihaz Kapsamı:** Aşağıdaki tüm fiziksel cihaz ölçümleri yalnızca **iPhone 15 (`iPhone15,4`, 60 Hz) · iOS 27.0** üzerinde alınmıştır; diğer iPhone modelleri ve iOS sürümleri için doğrulama kayıtları henüz eklenmemiştir.
- **`0.011 ms` (P95 `0.016 ms`) Kapsamı:** Bu süre yalnızca bellek içi `WordMatcherEngine` 500 kelimelik sıralı eşleştirme CPU işlem süresidir; mikrofon yakalama, konuşma tanıma (ASR) ve ağ aktarım gecikmesini kapsamaz.
- **`UI 0.00 ms` Açıklaması:** Yerleşik 4'lü sentetik benchmark çevrimdışı koşulduğunda aktif mikrofon akışı bulunmadığından `ReaderViewModel.averagePipelineLatencyMs` başlangıç değeri olan `0.00 ms` görünür.
- **Büyük Amfi Modu (Senaryo #16):** Fiziksel test, tek dokunuşla yazılımsal uzak-ses/tolerans profilinin uygulanmasını ve kapatıldığında önceki tüm ayarların geri yüklenmesini doğrular; 900 kişilik gerçek salonda akustik saha kaydı değildir.
- **Kanıt ve Artefakt Durumu:** `.xcresult` test paketleri, Instruments `.trace` kayıtları ve ham anonim telemetri JSON dosyaları henüz depoda ek dosya olarak barındırılmamaktadır; ölçüm satırları geliştiricinin fiziksel cihaz HUD/ekran kaydı oturumlarına dayanır.

## 1. Hedef Cihaz Matrisi (iPhone 15 · iOS 27.0)

Durum kodları: `GEÇTİ` · `KALDI` · `KISMI` · `Bekliyor`

| # | Senaryo / Doğrulama Alanı | Otomatik CI / Statik | iPhone 15 (iOS 27.0) | Kabul Kriteri |
|---|---|---|---|---|
| 1 | Soğuk Başlatma & Kütüphane (Açık tema varsayılan, 0 crash) | GEÇTİ (`XCTest`) | **GEÇTİ** (`< 1 sn`, `85 MB`, `60 FPS`) | İlk ekran < 1.5 sn, bellek < 100 MB |
| 2 | Metin Tabanlı & Çift Sütunlu Büyük PDF (400 syf, 50+ MB) | GEÇTİ (Streaming SHA-256) | **GEÇTİ** (Pik `177 MB → 109.9 MB`, `58–60 FPS`, çift sütun OK) | UI donmadan tamamlanır, sızıntısız dönüş |
| 3 | Taranmış/Hibrit PDF Cihaz İçi Vision OCR + Atla/İptal | GEÇTİ (`ImportCancelGate`) | **GEÇTİ** (301+199 syf ardışık, pik `227.7 MB → 123 MB`, `60 FPS`) | İptal/atla anında temizlenir, sızıntı yok |
| 4 | Apple Speech (Cihaz İçi) Canlı Okuma Takibi | GEÇTİ (`WordMatcherEngineTests`) | **GEÇTİ** (316 syf / 99.471 kel., `60 FPS`, `0 MB` delta) | Türkçe/İngilizce gecikme < 350 ms, kesintisiz vurgu |
| 5 | Deepgram EU Nova-3 Canlı Akış | GEÇTİ (`DeepgramReconnectTests`) | **GEÇTİ** (`100–131 WPM`, `106–117 MB`, `0.17–0.68 ms` eşl.) | `wss://api.eu.deepgram.com`, 40 ms PCM paketleme |
| 6 | Ağ Kesintisi (Uçak Modu) → Apple Fallback → Otomatik Bulut Dönüşü | GEÇTİ (`DeepgramReconnectTests`) | **GEÇTİ** (Deepgram geri dönüş OK, `129.5 → 121.5 MB`, `0 MB` delta, `60 FPS`) | Çevrimdışı yerel motora pürüzsüz düşüş; ağ gelince buluta otomatik dönüş |
| 7 | Okuma Toleransı (Harf Karıştırma, Atla/Ekle, Heceleme, Duraklama) | GEÇTİ (`SpeechToleranceTests`) | **GEÇTİ** (`22/22` bozuk/aksanlı + `500/500` sıralı, ort. `0.011 ms` / P95 `0.016 ms`) | `b-d / p-b`, 1–4 kelime atlama, duraklama güvenliği |
| 8 | Metin Dışı Konuşma (Off-Text) + Otomatik Kilitlenme | GEÇTİ (`SpeechToleranceTests`) | **GEÇTİ** (`isFinal` koruması + Off-Text + 45 sn sessizlik sonrası dönüş OK) | Metin dışı konuşmada yanlış sıçrama yok; dönüşte anında kilit |
| 9 | Otomatik Kaydırma + Dokunarak Başlatma + Sınıf Yakalama | GEÇTİ (Durum Makinesi) | **GEÇTİ** (1→10 hızlı kaydırma + otomatik sayfa yakalama OK) | Manuel kaydırma çakışmasız, otomatik yeniden kilitlenme |
| 10 | PiP Mini Kart + Arka Plan Sesli Takip (15+ dk) | KISMI (Birim testi; canlı AVPiP cihaz gerektirir) | **GEÇTİ** (25 dk arka plan + aktif oyun; `136.4 → 143.8 MB`, `+7.4 MB` delta, pik `236 MB`, `60 FPS`, ısı `Normal`) | Başka uygulamaya geçince PiP kopmaz, arka planda kapanmadan sürer |
| 11 | Telefon Çağrısı / Siri / Bluetooth Kulaklık Kesintisi & Medya Sıfırlama | GEÇTİ (`BackgroundAudioManager`) | **GEÇTİ** (Siri otomatik `Deepgram devam`, gelen çağrı OK, Bluetooth kulaklık canlı geçiş + sessize alma OK) | Kesinti veya kulaklık değişimi sonrası mikrofon otomatik toparlar |
| 12 | Sıra Uyarısı (İsim / Tetik Kelime + Yerel Bildirim + Titreşim) | GEÇTİ (`ReaderViewModelTests`) | **GEÇTİ** (Arka planda PiP `CANLI TAKİP → SIRA SENDE` + yerel bildirim + tek dokunuşla dönüş) | Arka planda bildirim + titreşim tetiklenir |
| 13 | Kelime Defteri + Yapay Zeka ile Açıkla (Gemini) | GEÇTİ (Form buton ayrımı) | **GEÇTİ** (Doğrudan Gemini kartı + Kelime Defteri kaydı + ayrı `Sözlükte Ara`) | AI butonu iOS sözlüğü açmaz, doğrudan Gemini kartını getirir |
| 14 | JSON Yedekleme / Geri Yükleme + Kütüphane Silme | GEÇTİ (`PersistenceAndVocabTests`) | **GEÇTİ** (`tLectio_Yedek.json` dışa/içe aktarım: ayarlar + 3 PDF ilerlemesi + oturum + kelime OK; silinen 50 MB PDF temizlendi) | JSON dışa/içe aktarımı eksiksiz geri yükler, silinen PDF önbelleği temizlenir |
| 15 | Apple Yeni Nesil `SpeechAnalyzer` Yolu | GEÇTİ (Kontrat testi) | **GEÇTİ** (`Apple Yeni Nesil` cihaz içi aktif doğrulandı) | Cihaz içi yeni nesil motor akıcı çalışır |

## 2. Ek Doğrulama Senaryoları (Çoklu Bulut STT, Amfi & Telemetri)

| # | Senaryo | Beklenen Sonuç | iPhone 15 (iOS 27.0) |
|---|---|---|---|
| 16 | Büyük Amfi Modu (Uzak Ses Profili) | Tek dokunuşla açılır; kapanınca önceki tüm ayarları eksiksiz geri yükler | **GEÇTİ** |
| 17 | Çoklu Bulut STT & `X-Goog-Api-Key` | Google Cloud STT anahtarı yalnızca HTTP başlığında gider; bulut motorları fallback + geri dönüş destekler | **KISMI** (Deepgram EU canlı + Google Cloud 403 hatasında 1 sn'de otomatik Cihaz İçi fallback canlı doğrulandı; `X-Goog-Api-Key` başlığı ve diğer bulut motorları `PartialGuardAndCloudSTTTests` ile doğrulandı; faturalı Google Cloud akışı kartlı hesap gerektirir) |
| 18 | Kısmi (Partial) Transkript Koruması | Geçici STT dalgalanmalarında erken sıçrama veya yanlış off-text tetiklenmez | **GEÇTİ** |
| 19 | Uçtan Uca Gecikme Telemetrisi | Stealth HUD'da Eşleştirme (`Eşl`) ve UI (`UI`) ms değerleri ayrı ayrı gözlemlenir | **GEÇTİ** (Sentetik testte aktif mik. yokken başlangıç `UI 0.00 ms`, `60 FPS`, hitch `4`) |

## 3. Büyük PDF + PiP + Arka Plan Profilleme & Hedef Eşikleri

USB ile bağlı fiziksel iPhone üzerinde macOS + Xcode 16+ Instruments komutları (Windows kullanıcıları uygulama içi Gizli Telemetri HUD + JSON Kopyala akışını kullanır):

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

| Metrik | Hedef Eşik | Ölçülen Değer (iPhone 15 · iOS 27.0) | Durum |
|---|---|---|---|
| PDF import / hızlı kaydırma tepe RAM (400 syf / 50+ MB) | < 300 MB | `177.0 MB` (4 sn'de `109.9 MB`) | **GEÇTİ** |
| Ardışık OCR tarama tepe RAM (301 + 199 syf) | < 300 MB | `227.7 MB` (`123.0 MB`'a temiz dönüş) | **GEÇTİ** |
| PiP + Arka Plan kararlı durum RAM (15+ dk) | < 150 MB (kalıcı artış yok) | `143.8 MB` (`+7.4 MB` delta, 25 dk arka plan) | **GEÇTİ** |
| Main Thread kare hızı / termal durum | `>= 55 FPS`, 0 kritik donma | `58–60 FPS`, Isı `Normal` | **GEÇTİ** |
| `AVAudioPCMBuffer` / `Data` sızıntısı | 0 kalıcı artış | `0 MB` delta (duraklatma ve ağ dönüşü sonrası) | **GEÇTİ** |

## 4. `DEVELOPMENT_TEAM` + İmzalama ve Gerçek Cihaza Yükleme

`project.yml` içindeki `DEVELOPMENT_TEAM: ""` ayarı, GitHub Actions'ta imzasız `tLectio.ipa` (Sideloadly) derlemesinin kırılmaması için bilinçli olarak boş bırakılmıştır.

- **Sideloadly (Windows / macOS):** GitHub Actions → `tLectio-Unsigned-IPA` çıktısından `tLectio.ipa` indirilip ücretsiz Apple ID ile iPhone'a yüklenir.
- **Xcode + Team ID (macOS):** `xcodegen generate` sonrası `DEVELOPMENT_TEAM="YOUR_10_CHAR_TEAM_ID" CODE_SIGN_STYLE=Automatic` ile imzalı derleme alınır.

## 5. Uzun Süreli Oturum ve Ek Donanım Notları (iPhone 15 · 20–22 Aralık 2026)

Bölüm 1–3'teki 19 senaryo özetine ek olarak, uzun süreli stres oturumlarının zaman damgalı özetleri aşağıdadır (kişisel belge adları anonimleştirilmiştir):

| Oturum | Kapsam | Ek Gözlem |
| :--- | :--- | :--- |
| **Yerleşik 4'lü Benchmark (22.12.2026)** | 500 sıralı + 22 bozuk/aksanlı + `isFinal`/45 sn + 10 syf PDFKit (1.440 kel.) | 10 syf PDFKit `60.8 ms` (`+1.2 MB`); RAM `119.8 MB` (pik `161.0 MB`), `60 FPS`, hitch `4` |
| **316 Syf / 99.471 Kelime Canlı Okuma** | 132 sn Apple Yeni Nesil cihaz içi takip | Pik `168.6 MB` → Duraklatma `125.4 MB` (`0 MB` delta), `60 FPS`, ısı `Normal` |
| **25 Dk Arka Plan + Aktif Oyun (22.12.2026)** | 316 syf Deepgram Nova-3 arka plan/PiP oturumu | Pik `236.0 MB` → kararlı `143.8 MB`, 0 çökme, okuma konumu korundu |
| **400 Syf / 50+ MB Çift Sütun Stres** | Görsel ağırlıklı çift sütun + Off-Text + hızlı kaydırma | Açılış `158.6 MB` → `106.9 MB`; kaydırma pik `177.0 MB` → `109.9 MB` |

## 6. Bellek Metrik Tanımları ve Standart Kanıt Şablonu

- **Başlangıç / Tepe / Bitiş RAM:** Oturum başı, yük altındaki en yüksek değer ve oturum duraklatıldıktan/temizlendikten sonraki yerleşik bellek kullanımı ayrı izlenir.
- **Sızıntı / Artık Bellek Farkı (Delta):** Bitiş RAM değerinin başlangıç RAM değerine kıyasla kalıcı artışıdır (bitiş RAM değeri başlangıçtan düşükse artık bellek artışı `0 MB` olarak raporlanır).

Yeni bir fiziksel cihaz doğrulaması eklendiğinde aşağıdaki standart alanlar kaydedilmelidir:

```markdown
- Tarih / Commit SHA: YYYY-AA-GG / <sha>
- Cihaz / iOS / Uygulama Sürümü: iPhone XX / iOS XX.X / 1.0.1
- Ses Motoru ve Başlangıç Koşulları: <motor>, <belge boyutu>, <ağ durumu>
- Bellek (Başlangıç → Tepe → Test Sonrası / Kalıcı Delta): XX MB → YY MB → ZZ MB (+Δ MB)
- Performans: <FPS>, Isı <Durum>, Eşleştirme <ms>, Ölçüm Yöntemi <HUD/Instruments>
- Sonuç ve Ekler: GEÇTİ | KISMI | KALDI (varsa .xcresult / .trace / anonim JSON bağlantısı)
```
