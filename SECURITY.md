# Güvenlik Politikası (Security Policy)

## Desteklenen Sürümler

| Sürüm | Destek Durumu | 
| ----- | ----- | 
| `1.0.x` — Desteklenen ön sürüm | Destekleniyor | 

> **Not:** `1.0.0` ve `1.0.1` kayıtları GitHub Releases üzerinde **ön sürüm (pre-release)** olarak yayımlanmıştır. İlk kararlı (`stable`) sürüm yayımlandığında bu tablo güncellenecektir.

## Güvenlik Açığı Bildirimi

Bir güvenlik açığı tespit ederseniz lütfen herkese açık Issue açmayın:

1. GitHub Security Advisories üzerinden özel bildirim oluşturun: https://github.com/thunderfwq-netizen/t-Lectio/security/advisories/new

2. GitHub Security Advisories sekmesi görünmüyorsa (depo ayarlarından henüz etkinleştirilmemişse), proje sahibine özel iletişim kanalı üzerinden ulaşın ve açık Issue başlığında teknik istismar detayı paylaşmayın.

3. Bildirimde etkilenen dosyayı, yeniden üretme adımlarını ve olası etki analizini paylaşın.

4. Hassas kullanıcı verisi, özel PDF belgesi veya gerçek API anahtarlarını rapora kesinlikle eklemeyin.

## Mimari Güvenlik İlkeleri

* Tüm API anahtarları yalnızca cihaz içi şifreli **iOS Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `kSecAttrSynchronizable = false`) içinde saklanır.

* Kaynak kodda sabit API anahtarı ve `try!` / `as!` kullanımı `.github/workflows/build-ios.yml` içindeki CI kalite kapısı ile engellenir.

* Dışa aktarılan JSON yedekleri API anahtarı içermez.

* Haftalık statik güvenlik taraması `.github/workflows/codeql.yml` (Pazar 03:00 UTC + manuel tetikleme) ile yürütülür.