# t'Lectio

**Track every spoken word on your PDF—in real time, right where it belongs.**

t'Lectio is an open-source iOS app (Swift / SwiftUI) that highlights spoken words live on your PDF during lectures, seminars, and guided reading sessions.

> **Languages:** [Türkçe](README.md) · English (`README.en.md`) · [Español](README.es.md)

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
