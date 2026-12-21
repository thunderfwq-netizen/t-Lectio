# t'Lectio — Fiziksel Cihaz Test Matrisi, Instruments ve İmzalama Kılavuzu

Bu doküman, **t'Lectio** (`com.tlectio.app`, dahili modül `PDFTakip`) için fiziksel iPhone doğrulama matrisini, eşzamanlı büyük PDF + PiP + arka plan Instruments profilleme komutlarını ve cihaz imzalama adımlarını özetler.

> **Platform Kapsamı:** `project.yml` içinde minimum hedef `iOS 18.0+` ve `TARGETED_DEVICE_FAMILY: "1"` (yalnızca iPhone) olarak tanımlıdır. Aşağıdaki fiziksel donanım kayıtları **iPhone 15 (iOS 26)** üzerinde doğrulanmıştır.

## 1. Temel Doğrulama Matrisi

Durumlar: `Geçti` · `Kısmi` · `Bekliyor` · `Kaldı`

| # | Senaryo | CI / Statik | Fiziksel Cihaz (iPhone 15) | Kabul Kriteri |
| :--- | :--- | :--- | :--- | :--- |
| 1 | Soğuk başlatma ve kütüphane | Geçti (`XCTest`) | Geçti (< 1 sn, 85 MB, 60 FPS) | İlk ekran < 1.5 sn, RAM < 100 MB, 0 çökme |
| 2 | Çift sütunlu büyük PDF (400 syf, 50+ MB) | Geçti (Streaming SHA-256) | Geçti (Pik 177 MB, kararlı 109.9 MB, 58–60 FPS) | Arayüz donmadan tamamlanır, sızıntı oluşmaz |
| 3 | Taranmış PDF Vision OCR ve atla/iptal | Geçti (`ImportCancelGate`) | Geçti (301 + 199 syf, pik 227.7 MB, dönüş 123 MB) | İptal anında bellek temizlenir, 60 FPS korunur |
| 4 | Apple cihaz içi canlı okuma takibi | Geçti (`WordMatcherEngineTests`) | Geçti (316 syf, 99.471 kelime, 60 FPS, 0 MB delta) | TR/EN gecikme < 350 ms, kesintisiz vurgu |
| 5 | Deepgram EU Nova-3 canlı akışı | Geçti (`DeepgramReconnectTests`) | Geçti (100–105 WPM, 106–117 MB, 0.17–0.68 ms eşl.) | `wss://api.eu.deepgram.com`, 40 ms PCM paketleme |
| 6 | Ağ kesintisi, yerel düşüş ve buluta dönüş | Geçti (`DeepgramReconnectTests`) | Kısmi (Yerel düşüş geçti; `NWPathMonitor` dönüşü tekrar test bekliyor) | Çevrimdışında yerel motora geçer, ağ gelince buluta döner |
| 7 | Okuma toleransı ve duraklama koruması | Geçti (`SpeechToleranceTests`) | Geçti (22/22 aksanlı, 500/500 sıralı eşleşme) | `b-d / p-b` toleransı, 1–4 kelime atlama, 2.2 sn duraklama |
| 8 | Metin dışı konuşma ve otomatik kilitlenme | Geçti (`SpeechToleranceTests`) | Geçti (Vurgu sabit kaldı, metne dönüşte devam etti) | Metin dışı konuşmada yanlış sıçrama olmaz |
| 9 | Otomatik kaydırma ve dokunarak başlatma | Geçti (Durum makinesi) | Geçti (1→10 hızlı kaydırma ve S.1/S.2/S.10 yakalama) | Manuel kaydırmayla çakışmaz, otomatik kilitlenir |
| 10 | PiP küçük kart ve arka plan takibi (15+ dk) | Kısmi (Birim testi var) | Bekliyor (15+ dk uzun koşu) | Başka uygulamada PiP kopmaz, kilit ekranında ses sürer |
| 11 | Çağrı, Siri ve Bluetooth geçişi | Geçti (`BackgroundAudioManager`) | Bekliyor (Fiziksel cihaz) | Kesinti ve AirPods değişimi sonrası mikrofon toparlar |
| 12 | Sıra uyarısı (bildirim ve titreşim) | Geçti (`ReaderViewModelTests`) | Bekliyor (Fiziksel cihaz) | Arka planda tetik kelimede bildirim ve titreşim çalışır |
| 13 | Kelime Defteri ve yapay zekâ açıklaması | Geçti (Buton ayrımı) | Bekliyor (Fiziksel cihaz) | AI butonu sistem sözlüğünü değil doğrudan AI kartını açar |
| 14 | JSON yedekleme, geri yükleme ve silme | Geçti (`PersistenceAndVocabTests`) | Kısmi (`NSFileCoordinator` düzeltildi, tekrar test bekliyor) | JSON eksiksiz geri yüklenir, silinen PDF önbelleği temizlenir |
| 15 | iOS 26 `SpeechAnalyzer` motor yolu | Geçti (Kontrat testi) | Geçti (Apple Yeni Nesil motoru aktif doğrulandı) | Yeni nesil cihaz içi motor akıcı çalışır |

## 2. Ek Doğrulama Senaryoları (Bulut STT, Amfi ve Telemetri)

| # | Senaryo | Beklenen Davranış | Fiziksel Cihaz (iPhone 15) |
| :--- | :--- | :--- | :--- |
| 16 | Büyük Amfi Modu (900+ kişi) | Tek dokunuşla açılır; kapatıldığında önceki tüm ayarları geri yükler | Bekliyor (Fiziksel cihaz) |
| 17 | Çoklu bulut STT ve `X-Goog-Api-Key` | Google Cloud anahtarı yalnızca HTTP başlığında gider; 7 bulut motoru yedekleme destekler | Bekliyor (Fiziksel cihaz) |
| 18 | Kısmi (`isFinal`) transkript koruması | Geçici STT dalgalanmalarında erken sıçrama veya hatalı `offTextSpeech` tetiklenmez | Geçti |
| 19 | Uçtan uca gecikme telemetrisi | `StealthDiagnosticsHUD` üzerinde eşleştirme (`Eşl`) ve arayüz (`UI`) süresi ayrı izlenir | Geçti (`Eşl` 0.17–0.68 ms, `UI` 1.16–6.72 ms) |

## 3. Eşzamanlı Büyük PDF + PiP + Arka Plan Profilleme

Instruments ölçümü **macOS, Xcode 16+ ve USB bağlı fiziksel iPhone** ile yapılır. Windows kullanıcıları uygulama içi **Gizli Telemetri HUD** ve **JSON Kopyala** akışını kullanabilir.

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
