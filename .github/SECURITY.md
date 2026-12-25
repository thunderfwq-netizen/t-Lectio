# Güvenlik Politikası (Security Policy)

## Desteklenen Sürümler

| Sürüm | Destek Durumu |
| :--- | :--- |
| `1.0.x` — Ön sürüm (`pre-release`) | Destekleniyor |

> **Not:** `1.0.0` (20 Aralık 2026) ve `1.0.1` (21 Aralık 2026) kayıtları GitHub Releases üzerinde **ön sürüm (pre-release)** olarak yayımlanmıştır. İlk kararlı (`stable`) sürüm yayımlandığında bu tablo güncellenecektir.

## Güvenlik Açığı Bildirimi

Bir güvenlik açığı tespit ederseniz lütfen herkese açık Issue veya Pull Request açmayın:

1. **Öncelikli Kanal (GitHub Security Advisories):** Özel bildirim oluşturun: https://github.com/thunderfwq-netizen/t-Lectio/security/advisories/new
2. **Güvenli Yedek Yol:** Depo ayarlarında GitHub Security Advisories henüz etkin değilse, açık Issue başlığında veya yorumunda teknik istismar detayı, istismar kodu veya hassas veri paylaşmadan yalnızca özel iletişim talebi oluşturun. (Bu depoda şu an doğrulanmış ayrı bir güvenlik e-posta adresi tanımlı değildir.)
3. **Bildirim İçeriği:** Etkilenen dosya veya bileşeni, yeniden üretme adımlarını ve olası etki analizini ekleyin.
4. **Veri Koruması:** Kişisel PDF belgelerini, ses kayıtlarını veya gerçek API anahtarlarını bildirimlere kesinlikle eklemeyin.

## Mimari Güvenlik İlkeleri ve Otomatik Kontroller

- **Cihaz İçi Keychain Koruması:** Tüm API anahtarları yalnızca şifreli **iOS Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `kSecAttrSynchronizable = false`) içinde saklanır ve JSON yedeklerine (`tLectio_Yedek.json`) dahil edilmez. Uygulama kaldırıldığında iOS'un Keychain kayıtlarını otomatik sileceği garanti edilmediğinden, anahtar temizliği için uygulama içi **Ayarlar → Servisler ve API → Anahtarı Sil** adımı kullanılmalıdır (ayrıntılar: [`PRIVACY.md`](docs/PRIVACY.md)).
- **HTTP Başlık Tabanlı Kimlik Doğrulama:** Tüm bulut STT ve AI sağlayıcılarına kimlik bilgileri URL sorgu parametresi yerine HTTP/WebSocket başlıklarıyla (`Authorization`, `X-Goog-Api-Key`, `x-goog-api-key`, `x-gladia-key`, `Ocp-Apim-Subscription-Key`, `xi-api-key`) iletilir.
- **CI Kalite Kapısı (`.github/workflows/build-ios.yml`):** Kod değişikliklerinde `PDFTakip/` içinde `try!` / `as!` kullanımı, `Info.plist` sözdizimi (`plutil -lint`) ve bilinen sabit anahtar önekleri (`sk-`, `AIza`, `dg_`) için temel düzenli ifade (regex) denetimi yürütülür. **Not:** Bu adım temel bir regex kontrolüdür; GitHub'ın tam kapsamlı Secret Scanning özelliğinin yerini tutmaz.
- **Statik Güvenlik Analizi (`.github/workflows/codeql.yml`):** Swift kaynak kodu üzerinde haftalık (Pazar 03:00 UTC) ve manuel (`workflow_dispatch`) CodeQL taraması yapılandırılmıştır.
