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
| `PDFTakipTests/` | Birim, eşleştirme ve dayanıklılık test paketleri |
| `PDFTakipUITests/` | Arayüz otomasyon testleri |

## Geliştirme Ortamı Kurulumu (macOS)

**Gereksinimler:** macOS 15+, Xcode 16.0+, iOS 18.0+ SDK ve [XcodeGen](https://github.com/yonaskolb/XcodeGen).

`.xcodeproj` dosyası `.gitignore` kapsamındadır; projeyi her zaman `project.yml` üzerinden üretin:

```bash
brew install xcodegen
xcodegen generate --spec project.yml
open PDFTakip.xcodeproj
