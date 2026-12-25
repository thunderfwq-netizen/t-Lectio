# t'Lectio Katkıda Bulunma Rehberi

t'Lectio (iOS) projesine katkıda bulunduğunuz için teşekkür ederiz. Bu rehber; geliştirme ortamını kurmanız, kod tabanında doğru modülü bulmanız ve değişikliklerinizi proje standartlarına uygun biçimde iletmeniz için hazırlanmıştır.

## Proje Adlandırması

| Kapsam | Ad | Kullanım Alanı |
| :--- | :--- | :--- |
| **Uygulama Vitrin Adı** | `t'Lectio` | `CFBundleDisplayName` ve kullanıcı arayüzü |
| **Dahili Modül Adı** | `PDFTakip` | `project.yml`, `PDFTakip/`, `PDFTakipTests/`, `PDFTakipUITests/` |

Birim ve arayüz testlerinin (`@testable import PDFTakip`), XcodeGen şemasının ve CI iş akışlarının kararlılığını korumak amacıyla dahili modül adı `PDFTakip` olarak korunmaktadır.

## Dizin ve Modül Yapısı

Yeni bir özellik veya düzeltme eklerken ilgili sorumluluk alanına göre şu dizin yapısını izleyin:

| Dizin | Sorumluluk Alanı |
| :--- | :--- |
| `PDFTakip/App/` | Uygulama giriş noktası (`PDFTakipApp`) ve yaşam döngüsü |
| `PDFTakip/Audio/` | Sınıf sesi DSP işleme, Apple STT, bulut STT akışı ve PiP |
| `PDFTakip/Core/` | Kelime eşleştirici, metin normalizasyonu, Vision OCR, AI ve `KeychainHelper` |
| `PDFTakip/Models/` | Ayar, oturum, kelime belirteci (`WordToken`) ve kütüphane modelleri |
| `PDFTakip/ViewModels/` | `ReaderViewModel` ve okuma akışı durum yönetimi |
| `PDFTakip/Views/` | Okuyucu, Odak Modu, Kütüphane, Kelime Defteri ve Ayarlar ekranları |
| `PDFTakipTests/` | 15 birim, eşleştirme ve dayanıklılık test paketi (108 `func test*` metodu) |
| `PDFTakipUITests/` | 1 arayüz otomasyon test paketi (5 `func test*` metodu) |

## Geliştirme Ortamı Kurulumu (macOS)

**Gereksinimler:** macOS 15+, Xcode 16.0+, iOS 18.0+ SDK ve [XcodeGen](https://github.com/yonaskolb/XcodeGen).

1. `.xcodeproj` dosyası `.gitignore` kapsamındadır; projeyi her zaman `project.yml` üzerinden üretin:

```bash
brew install xcodegen
xcodegen generate --spec project.yml
open PDFTakip.xcodeproj
```

2. İsteğe bağlı yerel kod kalitesi araçları (`.swiftlint.yml` ve `.swiftformat` yapılandırmaları depo kökünde bulunur; bu araçlar şu an CI'da otomatik çalışmaz, yerel kontrolde kullanılması önerilir):

```bash
brew install swiftlint swiftformat
swiftlint lint PDFTakip
swiftformat --lint PDFTakip
```

## Kod Standartları ve Güvenlik Kuralları

- **Zorunlu CI Kalite Kapısı (`.github/workflows/build-ios.yml`):**
  - Uygulama kodunda (`PDFTakip/`) kesinlikle `try!` veya `as!` kullanmayın.
  - Kaynak koda hiçbir API anahtarı veya gizli bilgi eklemeyin; tüm anahtarlar yalnızca `KeychainHelper` üzerinden yönetilir ve HTTP/WebSocket başlıklarıyla (`Authorization`, `X-Goog-Api-Key`, `x-goog-api-key`, `x-gladia-key`, `Ocp-Apim-Subscription-Key`, `xi-api-key`) iletilir.
  - `PDFTakip/Resources/Info.plist` dosyası `plutil -lint` kontrolünden hatasız geçmelidir.
- **İmzalama ve Entitlements Notu:** Proje tek hedefli (`single-target`) ve ücretsiz Apple ID / Sideloadly ile imzalanabilir olacak şekilde tasarlanmıştır; gereksiz özel `*.entitlements` yetenekleri eklemeyin.
- **Testler:** Her değişiklikten önce tüm birim test paketinin (`PDFTakipTests` — 15 dosya / 108 metot) geçtiğini doğrulayın. Fiziksel iPhone gerektiren akustik, PiP ve uzun oturum testleri için [`DEVICE_TEST_MATRIX.md`](docs/DEVICE_TEST_MATRIX.md) listesini referans alın.

## Test Yazma Standardı

- Tüm eşleştirme testleri deterministik `Date` enjeksiyonu (`now:`) kullanmalıdır; `Thread.sleep` veya zaman bağımlı kararsız (`flaky`) beklemeler kullanmayın.
- `UserDefaults` kullanan testler benzersiz bir `UserDefaults(suiteName: "com.tlectio.tests.\(UUID().uuidString)")` ile izole edilmeli ve `defer` bloğunda temizlenmelidir.
- Her yeni özellik veya hata düzeltmesi için `PDFTakipTests/` altında en az bir regresyon testi ekleyin.

## Commit Mesajı Kuralları (Conventional Commits)

Değişiklik geçmişini ve `CHANGELOG.md` bakımını kolaylaştırmak için [Conventional Commits](https://www.conventionalcommits.org/) biçimini kullanın:

- `feat:` Yeni kullanıcı özelliği (ör. `feat(audio): add adaptive silence timeout`)
- `fix:` Hata düzeltmesi (ör. `fix(ocr): prevent memory spike on 300+ page scans`)
- `docs:` Yalnızca dokümantasyon değişiklikleri (ör. `docs: align PRIVACY.md with KeychainHelper`)
- `test:` Test ekleme veya güncelleme (ör. `test(matcher): cover off-text recovery`)
- `refactor:` Davranış değiştirmeyen kod iyileştirmesi
- `ci:` GitHub Actions ve otomasyon güncellemeleri
- `chore:` Bakım ve yapılandırma işleri

## Pull Request Süreci

1. Depoyu fork'layın ve açıklayıcı bir dal (`branch`) açın (`feat/...`, `fix/...` veya `docs/...`).
2. Değişikliklerinizi küçük, odaklanmış commit'ler hâlinde tutun ve ilgili testleri ekleyin.
3. `.github/PULL_REQUEST_TEMPLATE.md` kontrol listesini doldurarak PR açıklamasında neyin değiştiğini, nasıl doğrulandığını ve varsa fiziksel cihazda test edilmesi gereken noktaları belirtin.
4. `**.md`, `LICENSE` ve `.gitignore` değişiklikleri `build-ios.yml` içinde `paths-ignore` ile dışarıda tutulduğu için yalnızca belge güncellemelerinde iOS derleme iş akışı tetiklenmez; bunun yerine `.github/workflows/docs-check.yml` otomatik olarak çalışır.

## Yeni Bulut STT Motoru Ekleme Kontrol Listesi

Projeye yeni bir bulut konuşma tanıma sağlayıcısı eklerken şu 6 noktayı eksiksiz güncelleyin:

- [ ] `PDFTakip/Models/ReadingSessionModels.swift`: `STTEngineMode` enum case'i, `isCloudProvider`, `shortDisplayName`, `apiKeyConsoleURL`, `billingDashboardURL`, `freeTierBadge`, `estimatedHourlyCostUSD`, `defaultFreeLimitMinutes`.
- [ ] `PDFTakip/Core/Storage/KeychainHelper.swift`: Sağlayıcıya özel Keychain anahtar deposu girişi.
- [ ] `PDFTakip/Audio/CloudSTTStreamingService.swift`: WebSocket veya HTTP başlık tabanlı kimlik doğrulama (URL `?key=` parametresi kullanmadan) ve `friendlyHTTPError` eşlemesi.
- [ ] `PDFTakip/Audio/SpeechPipelineCoordinator.swift`: Motor başlatma, `isFinal` iletimi ve bağlantı kopmasında Apple Speech'e otomatik yedek geçiş.
- [ ] `PDFTakip/Views/Settings/SettingsConnectionsAndBackupSubpages.swift`: Tek motorlu API anahtarı girişi ve kota/harcama göstergesi.
- [ ] `PDFTakipTests/PartialGuardAndCloudSTTTests.swift`: Sağlayıcı meta veri, HTTPS URL ve kota hesaplama testleri.
- [ ] `PRIVACY.md`: Yeni sağlayıcının veri türü, uç noktası, kimlik doğrulama başlığı ve gizlilik politikası bağlantısı.

## İlgili Belgeler

- Mimari ve sürüm geçmişi: [`README.md`](../README.md), [`CHANGELOG.md`](docs/CHANGELOG.md)
- Fiziksel cihaz doğrulama kayıtları: [`DEVICE_TEST_MATRIX.md`](docs/DEVICE_TEST_MATRIX.md)
- Gizlilik ve güvenlik politikaları: [`PRIVACY.md`](docs/PRIVACY.md), [`SECURITY.md`](SECURITY.md)
- Destek merkezi ve topluluk kuralları: [`SUPPORT.md`](SUPPORT.md), [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)
