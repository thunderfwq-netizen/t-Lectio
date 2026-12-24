<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-en.png">
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-en.png">
    <img alt="t'Lectio — Real-Time Voice-Guided PDF Tracking for iOS" src=".github/assets/hero-dark-en.png" width="100%">
  </picture>
  <p>
    <a href="README.md"><img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe</a> &nbsp;·&nbsp;
    <strong><img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English</strong> &nbsp;·&nbsp;
    <a href="README.es.md"><img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español</a>
  </p>
  <p>
    <a href="https://developer.apple.com/ios/"><img src="https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="iOS 18.0+"></a>
    <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-6.1%20%C2%B7%20Xcode%2016.4-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6.1 · Xcode 16.4"></a>
    <a href="https://developer.apple.com/xcode/swiftui/"><img src="https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20Vision%20OCR-1C1C1E?style=for-the-badge&logo=swift&logoColor=white" alt="SwiftUI PDFKit + Vision OCR"></a>
    <a href=".github/workflows/build-ios.yml"><img src="https://img.shields.io/badge/CI-108%20Unit%20%2B%205%20UI%20Tests-10B981?style=for-the-badge&logo=githubactions&logoColor=white" alt="CI Unit + UI Tests"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge" alt="License: MIT"></a>
  </p>
</div>

# t'Lectio

**Track every spoken word on your PDF—in real time, right where it belongs.**

t'Lectio is an open-source iOS app (`Swift` / `SwiftUI`) that highlights spoken words live on your PDF during lectures, seminars, and guided reading sessions.

## App Screenshots

<table>
  <tr>
    <td align="center" width="25%"><img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Focus Mode Live Tracking" width="210"><br><sub><b>Focus Mode · Live Tracking</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Picture-in-Picture Mini Card" width="210"><br><sub><b>PiP Mini Card</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Audio and Accessibility Settings" width="210"><br><sub><b>Audio &amp; Accessibility</b></sub></td>
    <td align="center" width="25%"><img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="PDF Reader and Live Telemetry" width="210"><br><sub><b>PDF Reader &amp; Telemetry</b></sub></td>
  </tr>
</table>

## System & Build Requirements

- **Minimum iOS:** `iOS 18.0+` (CI build toolchain: `Xcode 16.4`, `Swift 6.1`, `iOS 18.5 SDK`)
- **Apple SpeechAnalyzer (`iOS 26+`):** Guarded behind `#if compiler(>=6.2)`. Compiled only when building with **Xcode 26+ / Swift 6.2+**—excluded from Xcode 16.4 / Swift 6.1 CI IPA releases, which use `SFSpeechRecognizer` instead.
- **Project Generation:** `.xcodeproj` is generated from `project.yml` using [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Speech Engines, Protocols & Verification Matrix

| Engine | Protocol / Transport | Verification Status | Technical Notes |
| :--- | :--- | :--- | :--- |
| **Apple Speech** | `SFSpeechRecognizer` (On-Device / Apple Cloud) | Physical device + Simulator | Offline availability depends on device model, language pack, and iOS settings. |
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (`iOS 26+`) | Contract / Conditional build | Requires `#if compiler(>=6.2)` (Xcode 26+). |
| **Deepgram Nova-3 (EU)** | Real-time WebSocket | Unit tests + Live API contract | `wss://api.eu.deepgram.com`, 16 kHz Linear16 PCM. |
| **AssemblyAI / ElevenLabs / Speechmatics** | Real-time WebSocket | Unit tests + Protocol contract | Interim/final commit behavior varies by provider. |
| **OpenAI Whisper / Groq Whisper** | HTTP Chunked (`REST / WAV`) | Unit tests + Contract | Audio chunks are uploaded over periodic HTTP requests. |
| **Google Cloud STT / Azure AI Speech** | **HTTP Chunked (~2.2s · `REST / WAV`)** | Unit tests + Contract | Not WebSocket streaming; operates on ~2.2s HTTP audio chunks. |

## AI Services & Privacy

- **Contextual Word Meaning (`AIWordMeaningService.swift`):** Uses **Google Gemini API** only.
- **Contextual Turn Alert (`CloudAIClient.swift`):** Supports **Groq**, **Cloudflare Workers AI**, and **Google Gemini** (up to 2 providers per request).
- **Data Flow:** PDF parsing, Vision OCR, and word alignment run entirely on-device. Only when you enable a cloud STT engine or AI assistant is the relevant audio chunk or text snippet sent to the selected provider; all API keys are stored in the iOS **Keychain**. See [PRIVACY.md](PRIVACY.md) and [SECURITY.md](SECURITY.md).

## Performance & Testing

- **Matcher Engine (`WordMatcherEngine`):** The reported `0.011 ms` (P95: `0.016 ms`) figure measures in-memory word-matcher CPU time only—not end-to-end latency from microphone capture to PDF highlight.
- **Mandatory CI Gate (`.github/workflows/build-ios.yml`):** Every PR and release runs **108 unit tests (`PDFTakipTests`)** and **5 UI tests (`PDFTakipUITests`)** with no test-skip bypass. Every release ships with `tLectio.ipa`, `tLectio.ipa.sha256`, and `build-manifest.json`.
- **Physical Device Matrix:** [DEVICE_TEST_MATRIX.md](DEVICE_TEST_MATRIX.md)

## Repository Files & Wiki Guide

| Resource | Description |
| :--- | :--- |
| [Wiki Home](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home) | Central documentation hub |
| [Sideloadly Quick Install](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Sideloadly-Quick-Install) | Step-by-step unsigned IPA installation |
| [Speech Engines & Cost Analysis](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Speech-Engines-and-Cost-Analysis) | All 9 engines, transport protocols, and quotas |
| [Performance & Benchmarks](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Performance-and-Benchmarks) | CPU, latency, memory, and battery methodology |
| [Security, Privacy & Testing](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Security-Privacy-and-Testing) | Keychain security, network flow, and test architecture |
| [Troubleshooting & FAQ](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Troubleshooting-and-FAQ) · [SUPPORT.en.md](SUPPORT.en.md) | Common fixes and support channels |
| [CHANGELOG.md](CHANGELOG.md) · [CONTRIBUTING.md](CONTRIBUTING.md) | Release history and contribution guidelines |
