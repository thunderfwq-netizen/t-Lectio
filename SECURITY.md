# Güvenlik Politikası (Security Policy)

## Desteklenen Sürümler
| Sürüm | Destek Durumu |
|---|---|
| `1.0.x` (en güncel ön sürüm / kararlı) | Destekleniyor |

## Güvenlik Açığı Bildirimi
Bir güvenlik açığı tespit ederseniz lütfen herkese açık Issue açmayın:
1. GitHub deposundaki **Security → Advisories → Report a vulnerability** sekmesinden özel bildirim oluşturun.
2. Etkilenen dosyayı, yeniden üretme adımlarını ve varsa etki analizini paylaşın.
3. Hassas kullanıcı verisi, özel PDF belgesi veya gerçek API anahtarlarını rapora eklemeyin.

## Mimari Güvenlik İlkeleri
- Tüm API anahtarları yalnızca cihaz içi şifreli **iOS Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `kSecAttrSynchronizable = false`) içinde saklanır.
- Kaynak kodda sabit API anahtarı ve `try!` / `as!` kullanımı CI kalite kapısı ile engellenir.
- Dışa aktarılan JSON yedekleri API anahtarı içermez.
