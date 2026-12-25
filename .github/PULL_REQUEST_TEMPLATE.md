## 1. Özet ve Bağlam
<!-- Ne değişti ve neden yapıldı? İlgili Issue varsa ekleyin (otomatik kapatmak için: Fixes #123 veya Closes #123). -->

- **İlgili Issue:** <!-- Fixes # / İlgili değilse "Yok" yazın -->
- **Etkilenen Modüller:** <!-- Örn: Audio, Core/Matching, Core/PDF, ViewModels, Views/Settings, Docs, CI -->

## 2. Değişiklik Türü
- [ ] `feat` — Yeni kullanıcı özelliği (geriye dönük uyumlu)
- [ ] `fix` — Hata düzeltmesi veya regresyon önleme
- [ ] `perf` — Bellek, CPU, OCR veya gecikme iyileştirmesi
- [ ] `refactor` — Davranış değiştirmeyen mimari / kod iyileştirmesi
- [ ] `security` / `privacy` — Keychain, veri akışı, izin veya güvenlik güncellemesi
- [ ] `docs` — Yalnızca dokümantasyon (`README*`, `PRIVACY.md`, `SUPPORT.md`, Wiki bağlantıları)
- [ ] `ci` / `chore` — GitHub Actions, XcodeGen veya bakım değişikliği
- [ ] **Breaking Change** — Mevcut ayar, `tLectio_Yedek.json` şeması veya kullanıcı akışını etkiliyor

## 3. Doğrulama ve Test Kanıtı
<!-- Değişikliğin nasıl doğrulandığını kısaca belirtin. Uygulanmayan maddeleri boş bırakabilirsiniz. -->

### Otomatik ve Yerel Kontroller
- [ ] `PDFTakipTests` birim testleri geçti (`15` paket / `108`+ metot — CI veya yerel)
- [ ] Yeni özellik veya hata düzeltmesi için `PDFTakipTests/` altında regresyon testi eklendi
- [ ] Arayüz değişikliği varsa `PDFTakipUITests` yerel simülatörde doğrulandı
- [ ] Yalnızca belge/görsel değişikliğinde `docs-check.yml` doğrulaması geçecek şekilde kontrol edildi
- [ ] Yerel olarak `swiftlint lint PDFTakip` / `swiftformat --lint PDFTakip` çalıştırıldı (isteğe bağlı; CI'da otomatik değildir)

### Test Ortamı
| Alan | Bilgi |
| :--- | :--- |
| **Ortam** | <!-- Örn: GitHub Actions (macOS) / Yerel Xcode / Fiziksel iPhone 15 · iOS 27.0 --> |
| **Ses Motoru (ilgiliyse)** | <!-- Örn: Apple SpeechAnalyzer / Classic / Deepgram Nova-3 / İlgisiz --> |
| **Ölçüm / Çıktı (varsa)** | <!-- Örn: RAM Başlangıç → Tepe → Bitiş, FPS, eşleştirme ms --> |

## 4. Güvenlik, Gizlilik ve Platform Kontrol Listesi
- [ ] `PDFTakip/` içinde yeni `try!` veya `as!` kullanımı eklenmedi
- [ ] Kaynak koda, testlere, `Info.plist` dosyasına veya ekran görüntülerine API anahtarı / kişisel veri / özel PDF eklenmedi
- [ ] Yeni bulut/AI uç noktası eklendiyse kimlik doğrulama yalnızca HTTP/WebSocket başlığıyla (`Authorization`, `X-Goog-Api-Key` vb.) iletiliyor ve anahtar `KeychainHelper` içinde saklanıyor
- [ ] Tek hedefli (`single-target`) ve ücretsiz Apple ID / Sideloadly imzalama uyumluluğu bozulmadı (gereksiz `*.entitlements` eklenmedi)
- [ ] Ekran görüntüsü, log veya telemetri çıktısı paylaşıldıysa kişisel belge adları ve hassas veriler anonimleştirildi

## 5. Dokümantasyon Etkisi
- [ ] Veri akışı, izin, Keychain veya bulut sağlayıcı değişikliği varsa [`PRIVACY.md`](https://github.com/thunderfwq-netizen/t-Lectio/blob/main/.github/docs/PRIVACY.md) güncellendi
- [ ] Kullanıcıya dönük değişiklik varsa [`CHANGELOG.md`](https://github.com/thunderfwq-netizen/t-Lectio/blob/main/.github/docs/CHANGELOG.md) (`[Unreleased]`) güncellendi
- [ ] Fiziksel cihaz davranışı / bellek / PiP ölçümü eklendiyse [`DEVICE_TEST_MATRIX.md`](https://github.com/thunderfwq-netizen/t-Lectio/blob/main/.github/docs/DEVICE_TEST_MATRIX.md) güncellendi
- [ ] Yeni bir bulut STT motoru eklendiyse `CONTRIBUTING.md` içindeki 7 maddelik kontrol listesi tamamlandı

## 6. Ekran Görüntüsü / İnceleme Notları
<!-- Görsel değişiklik varsa "Önce / Sonra" ekran görüntülerini buraya ekleyin. -->
<!-- Fiziksel cihazda ayrıca doğrulanması gereken noktaları (PiP, Bluetooth, çağrı kesintisi, Büyük Amfi profili) belirtin. -->
