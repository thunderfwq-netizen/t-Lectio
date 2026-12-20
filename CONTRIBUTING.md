# t'Lectio'ya Katkıda Bulunma Rehberi

t'Lectio (iOS) projesine katkıda bulunmak istediğiniz için teşekkürler!

## Proje Adlandırma Notu (`t'Lectio` vs. `PDFTakip`)
- **Uygulama Vitrin Adı:** `t'Lectio` (`CFBundleDisplayName` ve kullanıcı arayüzü)
- **Dahili Xcode / Swift Modül Adı:** `PDFTakip` (`project.yml`, `PDFTakip/`, `PDFTakipTests/`, `PDFTakipUITests/`)
- Mevcut birim/UI testlerinin (`@testable import PDFTakip`), XcodeGen şemasının ve CI iş akışının kararlılığını korumak için dahili modül adı `PDFTakip` olarak korunmaktadır.

## Geliştirme Ortamı Kurulumu (macOS)
1. **Gereksinimler:** macOS 15+, Xcode 16+, iOS 18.0+ SDK, [XcodeGen](https://github.com/yonaskolb/XcodeGen).
2. Xcode projesini oluşturun (`.xcodeproj` dosyası `.gitignore` içindedir ve her zaman `project.yml` üzerinden üretilir):
   ```bash
   xcodegen generate --spec project.yml
   open PDFTakip.xcodeproj
   ```
3. İsteğe bağlı kod kalitesi araçları:
   ```bash
   brew install swiftlint swiftformat
   swiftlint lint PDFTakip
   ```

## Kod Standartları ve Güvenlik Kuralları
- **Zorunlu Kalite Kapısı (CI Quality Gate):**
  - Uygulama kodunda (`PDFTakip/`) kesinlikle `try!` veya `as!` kullanmayın.
  - Kaynak koda hiçbir API anahtarı veya gizli bilgi eklemeyin; tüm anahtarlar yalnızca `KeychainHelper` üzerinden yönetilir ve HTTP başlıklarıyla (`Authorization`, `X-Goog-Api-Key`, `Ocp-Apim-Subscription-Key`, `xi-api-key`) iletilir.
- **İmzalama ve Entitlements Notu:** Proje tek hedefli (single-target) ve ücretsiz Apple ID / Sideloadly ile imzalanabilir olacak şekilde tasarlanmıştır; gereksiz özel `*.entitlements` yetenekleri eklemeyin.
- **Testler:** Her değişiklikten önce tüm birim test paketinin (`PDFTakipTests`) geçtiğini doğrulayın. Fiziksel iPhone gerektiren akustik, PiP ve uzun oturum testleri için `DEVICE_TEST_MATRIX.md` listesini referans alın.

## Pull Request Süreci
1. Depoyu fork'layın ve açıklayıcı bir dal (branch) açın (`feat/...` veya `fix/...`).
2. Değişikliklerinizi küçük, odaklanmış commit'ler hâlinde tutun ve ilgili testleri ekleyin.
3. PR açıklamasında neyin değiştiğini, nasıl doğrulandığını ve varsa fiziksel cihazda test edilmesi gereken noktaları belirtin.

## Detaylı Geliştirici Dokümantasyonu
Mimari diyagramlar, DSP akışı ve motor detayları için [t'Lectio GitHub Wiki — Geliştirici ve Katkı Rehberi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Gelistirici-ve-Katki-Rehberi) sayfasını inceleyebilirsiniz.

## Test Yazma Standardı
- Tüm eşleştirme testleri deterministik `Date` enjeksiyonu (`now:`) kullanmalıdır; `Thread.sleep` veya zaman bağımlı flaky bekleme kullanmayın.
- `UserDefaults` kullanan testler benzersiz bir `UserDefaults(suiteName: "com.tlectio.tests.\(UUID().uuidString)")` ile izole edilmeli ve `defer` bloğunda temizlenmelidir.
- Her yeni özellik veya hata düzeltmesi için en az bir regresyon testi (`PDFTakipTests/`) ekleyin.

## Yeni Bulut STT Motoru Ekleme Checklist'i
Projeye yeni bir bulut konuşma tanıma sağlayıcısı eklerken şu 6 noktayı eksiksiz güncelleyin:
- [ ] `PDFTakip/Models/ReadingSessionModels.swift`: `STTEngineMode` enum case'i, `isCloudProvider`, `shortDisplayName`, `apiKeyConsoleURL`, `billingDashboardURL`, `freeTierBadge`, `estimatedHourlyCostUSD`, `defaultFreeLimitMinutes`.
- [ ] `PDFTakip/Core/Storage/KeychainHelper.swift`: Sağlayıcıya özel Keychain anahtar deposu girişi.
- [ ] `PDFTakip/Audio/CloudSTTStreamingService.swift`: WebSocket veya HTTP başlık tabanlı kimlik doğrulama (kesinlikle URL `?key=` parametresi kullanmadan) ve `friendlyHTTPError` eşlemesi.
- [ ] `PDFTakip/Audio/SpeechPipelineCoordinator.swift`: Motor başlatma, `isFinal` iletimi ve bağlantı kopmasında Apple Speech'e otomatik yedek geçiş.
- [ ] `PDFTakip/Views/Settings/SettingsConnectionsAndBackupSubpages.swift`: Tek motorlu API anahtarı girişi ve kota/harcama göstergesi.
- [ ] `PDFTakipTests/PartialGuardAndCloudSTTTests.swift`: Sağlayıcı meta veri, HTTPS URL ve kota hesaplama testleri.
