# t'Lectio vX.Y.Z (Build N)

## 1. Derleme ve Doğrulama Manifesti
- **Sürüm Etiketi:** `vX.Y.Z` *(tekil etiket — eski/etiketsiz taslak kayıtlar temizlenmelidir)*
- **Build Numarası:** `N`
- **Commit SHA:** `<40-char-sha>`
- **IPA SHA-256:** `<sha256>` *(ayrıca `tLectio.ipa.sha256` ve `build-manifest.json` ekindedir)*
- **Derleme Ortamı:** `macOS 15 ARM64 · Xcode 16.4 · Swift 6.1 · iOS 18.5 SDK (Deployment Target: iOS 18.0)`
- **SpeechAnalyzer (`#if compiler(>=6.2)`):** `false` *(Xcode 16.4 CI paketlerinde derlenmez; Apple Speech kullanılır)*

## 2. Değişiklikler
- ...

## 3. Bilinen Sorunlar ve Kısıtlar
- Google Cloud STT ve Azure AI Speech ~2,2 sn HTTP parça tabanlıdır (sürekli WebSocket değildir).
- `SpeechAnalyzer` yalnızca Xcode 26+ / Swift 6.2+ derlemelerinde aktiftir.

## 4. Test Kapsamı
- **CI Birim Testleri (`PDFTakipTests`):** 15/15 geçti
- **CI UI Testleri (`PDFTakipUITests`):** Geçti *(Release kapısı zorunlu)*
- **Fiziksel Cihaz Doğrulaması:** Commit `<sha>` ile eşleştirilmiş cihaz modeli, iOS sürümü ve canlı motor test özeti
