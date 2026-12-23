# Destek ve Yardım Merkezi (SUPPORT.md)

> **International Users:** This support hub is maintained in Turkish alongside our 30-page trilingual GitHub Wiki. Quick links: [English Troubleshooting & FAQ](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Troubleshooting-and-FAQ) · [English Wiki Home](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home) · [Solución de Problemas y FAQ (ES)](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Solucion-de-Problemas-y-FAQ) · [Wiki en Español](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Home).

---

## A. Destek Kapsamı

Bu belge **t'Lectio (iOS 18.0+ / iPhone)** uygulamasının kurulumu, ses motoru yapılandırması, PDF/OCR işleme, arka plan PiP kullanımı, hata bildirimleri ve özellik talepleri için resmi yardım merkezidir.

### t'Lectio Destek Kapsamı ile Üçüncü Taraf Hizmet Sınırı

| Konu | Kimin Sorumluluğunda? | Başvuru Kanalı |
| :--- | :--- | :--- |
| Uygulama hataları, kelime eşleştirme, PDFKit/OCR, PiP, JSON yedekleme, XcodeGen/Sideloadly derleme | **t'Lectio Açık Kaynak Projesi** | [GitHub Issues](https://github.com/thunderfwq-netizen/t-Lectio/issues) & [GitHub Wiki](https://github.com/thunderfwq-netizen/t-Lectio/wiki) |
| Apple ID / Sideloadly 7 günlük ücretsiz imzalama kısıtı, iOS mikrofon/bildirim izinleri, Apple Speech dil modeli indirmeleri | **Apple / iOS Sistemi** | iOS Ayarlar & Apple Destek |
| Bulut STT hesap faturalandırması, ücretsiz kredi bitişi, 401/402/403 kota ve API politikaları | **İlgili Bulut STT Sağlayıcısı** (Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure, ElevenLabs) | İlgili sağlayıcının kendi konsolu ve destek ekibi |
| Gemini, Groq veya Cloudflare Workers AI API kotaları ve erişim sınırları | **İlgili Yapay Zekâ Sağlayıcısı** | Google AI Studio / Groq Console / Cloudflare Dashboard |

---

## B. Konu Bazlı Destek Kategorileri

| # | Kategori | Doğrudan Kaynak |
| :--- | :--- | :--- |
| 1 | **Kurulum ve Sideloadly (Windows / macOS)** | [Wiki — Sideloadly Hızlı Kurulum](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sideloadly-Hizli-Kurulum) |
| 2 | **Xcode / XcodeGen ile Kaynak Koddan Derleme** | [`README.md` — Kurulum ve Derleme](README.md#kurulum) · [`CONTRIBUTING.md`](CONTRIBUTING.md) |
| 3 | **Ses Motorları, API Anahtarı ve Maliyet Analizi** | [Wiki — Ses Motorları ve Maliyet Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Ses-Motorlari-ve-Maliyet-Analizi) |
| 4 | **Büyük Amfi Modu ve Konuşma Toleransı** | [Wiki — Büyük Amfi Modu ve Tolerans](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Buyuk-Amfi-Modu-ve-Tolerans) |
| 5 | **PDF Okuma, Taranmış PDF ve Vision OCR** | [Wiki — Mimari ve Ses DSP Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Mimari-ve-Ses-DSP-Analizi) |
| 6 | **Arka Plan Dinleme, PiP ve Sıra Uyarısı** | [Wiki — Sorun Giderme ve SSS](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sorun-Giderme-ve-SSS) |
| 7 | **Performans, Bellek ve Cihaz Doğrulama Matrisi** | [`DEVICE_TEST_MATRIX.md`](DEVICE_TEST_MATRIX.md) · [Wiki — Performans ve Ölçüm](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Performans-ve-Olcum-Metodolojisi) |
| 8 | **Gizlilik, Keychain ve JSON Yedekleme** | [`PRIVACY.md`](PRIVACY.md) · [Wiki — Güvenlik, Gizlilik ve Test](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Guvenlik-Gizlilik-ve-Test-Mimarisi) |
| 9 | **Bilinen Sorunlar ve Platform Sınırlamaları** | [Wiki — Bilinen Sorunlar ve Sınırlamalar](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Bilinen-Sorunlar-ve-Sinirlamalar) |
| 10 | **Güvenlik Açığı Bildirimi** | [`SECURITY.md`](SECURITY.md) (herkese açık Issue açmayın) |

---

## C. Sık Karşılaşılan Sorunlar ve Çözüm Adımları (Kaynak Kod Doğrulamalı)

1. **Sideloadly ile yüklediğim uygulama 7 gün sonra açılmıyor:** Ücretsiz Apple ID sertifikaları 7 gün geçerlidir. Uygulamayı silmeden Sideloadly üzerinden aynı Apple ID ile yeniden imzalayıp yükleyin; yerel verileriniz korunur.
2. **Mikrofon dinlemiyor veya konuşma tanıma başlamıyor:** **iOS Ayarlar → t'Lectio** altında **Mikrofon** ve **Konuşma Tanıma** izinlerinin açık olduğundan emin olun.
3. **Apple Yeni Nesil (`SpeechAnalyzer`) ilk açılışta internet istiyor:** Seçili dilin cihaz içi modeli henüz indirilmemişse `AssetInventory` üzerinden bir kerelik model indirmesi gerekir. Model kurulduktan sonra çevrimdışı çalışır.
4. **Apple Klasik (`SFSpeechRecognizer`) çevrimdışı çalışmıyor:** Seçili dil veya cihaz yerel tanımayı desteklemiyorsa iOS Apple Bulut'a geçebilir. **Ayarlar → Ses ve Okuma** içinden cihaz içi tercihi kontrol edin ve iOS Klavye/Dikte dil paketinin kurulu olduğundan emin olun.
5. **Bulut STT `401` / `403` hatası veriyor ve Cihaz İçi motora düşüyor:** API anahtarınız hatalı, süresi dolmuş veya sağlayıcı hesabında faturalandırma/bölge (ör. Google Cloud Speech-to-Text API veya Azure bölgesi) etkinleştirilmemiş olabilir. Uygulama kesinti yaşamamanız için otomatik Apple yerel motoruna düşer; **Ayarlar → Servisler ve API** üzerinden anahtarı ve sağlayıcı konsolunu doğrulayın.
6. **Taranmış PDF'de kelime vurgusu görünmüyor veya yavaş işleniyor:** Taranmış sayfalar cihaz içi **Vision OCR** ile işlenir; cihaz ısındığında (`thermalState: serious/critical`) veya Düşük Güç Modu açıkken OCR çözünürlüğü otomatik düşürülür. Çok bozuk bir sayfada **Atla** seçeneğini kullanabilirsiniz.
7. **Başka uygulamaya geçince PiP (Küçük Kart) görünmüyor:** **iOS Ayarlar → Genel → Resim İçinde Resim → PiP'i Otomatik Başlat** seçeneğinin açık olduğundan ve canlı dinlemenin aktif olduğundan emin olun.
8. **Konuşmacı PDF dışına çıkınca vurgu yanlış yere sıçrıyor:** **Ayarlar → Ses ve Okuma** ekranından **PDF Dışı Konuşma Gecikmesi** değerini artırın veya yüksek yankılı ortamlarda **Büyük Amfi Modu** profilini açın.
9. **Yapay Zekâ kelime açıklaması "API anahtarı eksik" uyarısı veriyor:** Kelime açıklaması için **Ayarlar → Servisler ve API** ekranına geçerli bir **Google Gemini** anahtarı eklemeniz gerekir. İnternetsiz kullanım için aynı karttaki **Sözlükte Ara** (yerleşik iOS sözlüğü) seçeneğini kullanabilirsiniz.
10. **Uygulamayı sildim ama yeniden kurunca eski API anahtarım duruyor:** iOS, uygulama kaldırıldığında Keychain kayıtlarını otomatik silmeyebilir. Anahtarları kesin olarak kaldırmak için **Ayarlar → Servisler ve API** üzerinden her anahtarın yanındaki **Anahtarı Sil** düğmesini kullanın (bkz. [`PRIVACY.md`](PRIVACY.md#5-ios-keychain-ve-api-anahtarı-güvenliği-keychainhelperswift)).

---

## D. Hata Bildirimi (Bug Report) Süreci

Yeni bir hata bildirmeden önce [mevcut Issues listesini](https://github.com/thunderfwq-netizen/t-Lectio/issues) ve [Bilinen Sorunlar](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Bilinen-Sorunlar-ve-Sinirlamalar) sayfasını kontrol edin. Sorun kayıtlı değilse [GitHub Issues — Bug Report](https://github.com/thunderfwq-netizen/t-Lectio/issues/new/choose) şablonunu kullanarak şu bilgileri eksiksiz paylaşın:

- **Uygulama sürümü / derleme** (ör. `1.0.1` veya commit SHA)
- **Cihaz modeli ve iOS sürümü** (ör. `iPhone 15 · iOS 18.x / 27.0`)
- **Aktif ses motoru ve okuma dili** (ör. `Apple Yeni Nesil`, `Deepgram Nova-3`, `tr-TR`)
- **Ağ ve ortam durumu** (Wi-Fi / Hücresel / Çevrimdışı, normal sınıf / Büyük Amfi Modu)
- **Adım adım yeniden üretme yönergesi**
- **Beklenen davranış ve gerçekleşen davranış**
- **Varsa anonimleştirilmiş telemetri özeti** (kişisel dosya adları ve anahtarlar temizlenmiş olarak)

---

## E. Özellik Talebi (Feature Request) Şablonu

Yeni özellik önerileri için [GitHub Issues — Feature Request](https://github.com/thunderfwq-netizen/t-Lectio/issues/new/choose) şablonunu kullanın ve şu 4 başlığı yanıtlayın:

```markdown
### 1. Problem veya İhtiyaç
Hangi kullanım senaryosunda (ör. amfi, taranmış PDF, PiP, erişilebilirlik) eksiklik yaşıyorsunuz?

### 2. Önerilen Çözüm
Uygulamanın nasıl davranmasını istersiniz?

### 3. Alternatifler
Şu an kullandığınız geçici bir çözüm var mı?

### 4. Gizlilik ve Platform Etkisi
Bu özellik ek izin, bulut servisi veya yeni bir iOS yeteneği (entitlement) gerektiriyor mu?
```

---

## F. Gizlilik ve Güvenlik Uyarıları

- **Kesinlikle paylaşmayın:** API anahtarları (`sk-`, `AIza`, `dg_`, Bearer/token), parolalar, kişisel veya telifli PDF dosyaları, ham ses kayıtları, öğrenci/kişi adları veya anonimleştirilmemiş `tLectio_Yedek.json` dosyaları herkese açık Issue'lara **eklenmemelidir**.
- **Güvenlik açıkları:** Güvenlik zafiyeti şüphesinde herkese açık Issue açmayın; [`SECURITY.md`](SECURITY.md) dosyasındaki özel bildirim sürecini izleyin.

---

## G. Destek Beklentileri

t'Lectio gönüllü olarak sürdürülen açık kaynaklı bir projedir. **Garanti edilmiş bir yanıt süresi (SLA) bulunmamaktadır.** Hata bildirimleri ve özellik talepleri proje bakım sürecinin uygunluğuna ve etki önceliğine göre değerlendirilir. Eksiksiz yeniden üretme adımı içeren bildirimler çok daha hızlı incelenebilir.

---

## H. Doğrulanmış GitHub Wiki Dizini (30 Sayfa: 10 TR / 10 EN / 10 ES)

| Türkçe (10 Sayfa) | English (10 Pages) | Español (10 Páginas) |
| :--- | :--- | :--- |
| [Ana Sayfa](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Home) | [Home](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home) | [Inicio](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Home) |
| [Sideloadly Hızlı Kurulum](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sideloadly-Hizli-Kurulum) | [Sideloadly Quick Install](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Sideloadly-Quick-Install) | [Instalación Rápida Sideloadly](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Instalacion-Rapida-Sideloadly) |
| [Mimari ve Ses DSP Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Mimari-ve-Ses-DSP-Analizi) | [Architecture and Audio DSP](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Architecture-and-Audio-DSP) | [Arquitectura y DSP de Audio](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Arquitectura-y-DSP-de-Audio) |
| [Ses Motorları ve Maliyet Analizi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Ses-Motorlari-ve-Maliyet-Analizi) | [Speech Engines and Cost Analysis](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Speech-Engines-and-Cost-Analysis) | [Motores de Voz y Análisis de Costes](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Motores-de-Voz-y-Analisis-de-Costes) |
| [Büyük Amfi Modu ve Tolerans](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Buyuk-Amfi-Modu-ve-Tolerans) | [Amphitheater Mode and Tolerance](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Amphitheater-Mode-and-Tolerance) | [Modo Gran Auditorio y Tolerancia](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Modo-Gran-Auditorio-y-Tolerancia) |
| [Performans ve Ölçüm Metodolojisi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Performans-ve-Olcum-Metodolojisi) | [Performance and Benchmarks](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Performance-and-Benchmarks) | [Rendimiento y Métricas](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Rendimiento-y-Metricas) |
| [Güvenlik, Gizlilik ve Test Mimarisi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Guvenlik-Gizlilik-ve-Test-Mimarisi) | [Security, Privacy and Testing](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Security-Privacy-and-Testing) | [Seguridad, Privacidad y Pruebas](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Seguridad-Privacidad-y-Pruebas) |
| [Geliştirici ve Katkı Rehberi](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Gelistirici-ve-Katki-Rehberi) | [Developer and Contributor Guide](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Developer-and-Contributor-Guide) | [Guía de Desarrollo y Contribución](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Guia-de-Desarrollo-y-Contribucion) |
| [Bilinen Sorunlar ve Sınırlamalar](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Bilinen-Sorunlar-ve-Sinirlamalar) | [Known Issues and Limitations](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Known-Issues-and-Limitations) | [Problemas Conocidos y Limitaciones](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Problemas-Conocidos-y-Limitaciones) |
| [Sorun Giderme ve SSS](https://github.com/thunderfwq-netizen/t-Lectio/wiki/Sorun-Giderme-ve-SSS) | [Troubleshooting and FAQ](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Troubleshooting-and-FAQ) | [Solución de Problemas y FAQ](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Solucion-de-Problemas-y-FAQ) |
