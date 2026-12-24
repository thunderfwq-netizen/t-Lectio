# Kullanıcı Hata Giderme ve Destek Rehberi / Support Guide

## Sık Karşılaşılan Durumlar ve Çözümler
1. **Taranmış PDF'te kelimeler seçilmiyor / takip başlamıyor:**
   - Belge görüntü tabanlıysa üstteki Vision OCR hazırlık çubuğunun tamamlanmasını bekleyin. Orijinal PDF dosyanız değiştirilmez.
2. **Apple Speech çevrimdışı çalışmıyor:**
   - iOS *Ayarlar > Genel > Klavye > Dikte Dilleri* menüsünden kullandığınız dil paketinin cihaza indirildiğini kontrol edin. Bazı cihaz ve dillerde iOS ağ bağlantısı isteyebilir.
3. **Bulut ses motoru bağlanmıyor veya gecikiyor:**
   - *Ayarlar > Servisler ve API* ekranında API anahtarınızı (Azure için ek olarak bölge kodunu) doğrulayın.
   - **Google Cloud STT** ve **Azure AI Speech** ~2,2 sn HTTP parça gönderimi kullanır. Daha düşük gecikmeli sürekli WebSocket akışı için **Deepgram Nova-3** veya **Speechmatics** tercih edin.
4. **Yapay Zekâ Kelime Anlamı açılmıyor:**
   - Kelime açıklaması (`AIWordMeaningService`) yalnızca **Google Gemini API** anahtarı kullanır. Anahtar eklemeden de yerleşik iOS sözlüğünü çevrimdışı kullanabilirsiniz.
5. **Arka Plan Küçük Kartı (PiP) görünmüyor:**
   - iOS *Ayarlar > Genel > Resim İçinde Resim* seçeneğinin açık olduğundan emin olun.
6. **IPA Doğrulama (SHA-256):**
   - İndirdiğiniz IPA dosyasını Release ekindeki `tLectio.ipa.sha256` ve `build-manifest.json` ile doğrulayın (`shasum -a 256 -c tLectio.ipa.sha256`).

## Hata Kaydı Açarken Paylaşmanız Gerekenler
- iPhone modeli ve iOS sürümü
- Uygulama sürümü, Build numarası ve `build-manifest.json` içindeki Commit SHA
- Kullanılan ses motoru ve kısa yeniden üretme adımları
