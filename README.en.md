<div align="center">
  <img alt="t'Lectio — Real-Time Voice-Guided PDF Tracking for iOS" src=".github/assets/hero-dark.png" width="100%">

  <p>[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](README.md) &nbsp;·&nbsp; **<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English** &nbsp;·&nbsp; [<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](README.es.md)</p>

  <p>
[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-6.1%20%C2%B7%20Xcode%2016.4-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20Vision%20OCR-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![CI](https://img.shields.io/badge/CI-Unit%20%2B%20UI%20Tests-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)
  </p>
</div>

# t'Lectio

**Track every spoken word on your PDF—in real time, right where it belongs.**

t'Lectio is an open-source iOS app (Swift / SwiftUI) that highlights spoken words live on your PDF during lectures, seminars, and guided reading sessions.



## App Screenshots

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/01_Canli_PDF_Takibi.webp" alt="Live PDF Tracking" width="200"><br><sub><b>Live PDF Tracking</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/02_Odak_Modu_OLED.webp" alt="Focus Mode (OLED)" width="200"><br><sub><b>Focus Mode (OLED)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/03_Odak_Modu_Sepya.webp" alt="Focus Mode (Sepia)" width="200"><br><sub><b>Focus Mode (Sepia)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/04_Yapay_Zeka_Sozluk.webp" alt="AI Context Dictionary" width="200"><br><sub><b>AI Context Dictionary</b></sub></td>
  </tr>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/05_PiP_3_Tema.webp" alt="PiP Mini Card (3 Themes)" width="200"><br><sub><b>PiP Mini Card (3 Themes)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/06_Akilli_Kutuphane.webp" alt="Smart Library" width="200"><br><sub><b>Smart Library</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/07_Kelime_Atlama.webp" alt="Instant Word Jump" width="200"><br><sub><b>Instant Word Jump</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/08_Buyuk_Amfi_Ayarlar.webp" alt="Lecture Hall & Settings" width="200"><br><sub><b>Lecture Hall & Settings</b></sub></td>
  </tr>
</table>

## System & Build Requirements
- **Minimum iOS:** `iOS 18.0+` (current CI toolchain: `Xcode 16.4`, `Swift 6.1`, `iOS 18.5 SDK`)
- **Apple SpeechAnalyzer (`iOS 26+`):** Guarded by `#if compiler(>=6.2)`. Compiled only when building with **Xcode 26+ / Swift 6.2+**—excluded from current Xcode 16.4 / Swift 6.1 CI IPA releases, which use Apple Speech instead.

## Speech Engines, Protocols & Verification Matrix
| Engine | Protocol / Transport | Verification Status | Technical Notes |
| :--- | :--- | :--- | :--- |
| **Apple Speech** | `SFSpeechRecognizer` (On-Device / Apple) | Physical Device (Live) | Works offline on supported devices with downloaded language packs; network requirements depend on device and language. |
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (iOS 26+) | Xcode 26+ / Swift 6.2+ Only | Not compiled in Xcode 16.4 CI releases. |
| **Deepgram Nova-3** | WebSocket (WSS · Streaming) | Physical Device (Live) | Bring-your-own API key. |
| **ElevenLabs Scribe** | WebSocket (WSS · Streaming) | Contract / API + Partial Live | Segment `commit: false` handling and reconnect resilience tracked separately. |
| **AssemblyAI / Speechmatics / Gladia** | WebSocket (WSS · Streaming) | Contract / API Metadata | Per-provider long-session live benchmarks reported separately. |
| **Google Cloud STT** | **HTTP Chunked (~2.2s · REST)** | Partial (Billing required; 403 fallback verified) | Not continuous WebSocket streaming; sends ~2.2s audio chunks over HTTP. |
| **Azure AI Speech** | **HTTP Chunked (~2.2s · WAV)** | Contract / API Metadata | Not continuous WebSocket streaming; sends ~2.2s WAV chunks over HTTP. |

## AI Services & Privacy
t'Lectio runs **with no intermediary backend**. All cloud requests go directly from your iPhone to the provider you choose, and API keys stay inside **iOS Keychain** (never exported in JSON backups):
1. **AI Word Meaning (`AIWordMeaningService.swift`):** Uses **Google Gemini API only**, sending solely the tapped word and short surrounding context. Without a key, iOS's built-in dictionary works offline.
2. **Contextual Turn & Trigger Alerts (`CloudAIClient.swift`):** Manages **Groq, Cloudflare Workers AI, and Gemini**, attempting **at most 2 providers per request**.

## Performance Scope & CI Release Gate
- **`0.011 ms` (P95: `0.016 ms`):** Measures in-memory `WordMatcherEngine` CPU time only—**not end-to-end microphone-to-highlight latency**, which depends on the speech engine, iPhone model, and network.
- **Mandatory CI Gate:** Every Pull Request and tagged release runs both `PDFTakipTests` (unit) and `PDFTakipUITests` (UI); releasing without passing tests is disabled. Every IPA ships alongside `tLectio.ipa.sha256` and `build-manifest.json`.

## Support & Technical Wiki
- User troubleshooting guide: [`SUPPORT.en.md`](SUPPORT.en.md)
- Technical Wiki (EN): `wiki/en/Home.md`, `wiki/en/Speech-Engines-and-Protocols.md`, `wiki/en/AI-Services-and-Privacy.md`, `wiki/en/Performance-and-Verification.md`