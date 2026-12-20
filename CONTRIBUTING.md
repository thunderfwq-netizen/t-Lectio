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
