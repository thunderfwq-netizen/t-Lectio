<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-en.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-en.png">
  <img alt="t'Lectio — Real-Time Audio-Based PDF Reading Assistant" src=".github/assets/hero-dark-en.png" width="100%">
</picture>

<br/>
<br/>

**[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](https://github.com/thunderfwq-netizen/t-Lectio)** &nbsp;·&nbsp; **<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English** &nbsp;·&nbsp; **[<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español](README.es.md)**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Cloud%20Engines-0EA5E9?style=for-the-badge)](#comparison)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)

<br/>

**[Features](#features)** &nbsp;·&nbsp;
**[How It Works](#architecture)** &nbsp;·&nbsp;
**[Engine & Profiles](#comparison)** &nbsp;·&nbsp;
**[Setup](#setup)** &nbsp;·&nbsp;
**[Screenshots](#screenshots)** &nbsp;·&nbsp;
**[Tests](#tests)** &nbsp;·&nbsp;
**[Privacy](#privacy)** &nbsp;·&nbsp;
**[Support](SUPPORT.md)**

</div>

---

> [!TIP]
> **Get started offline with zero setup:** `t'Lectio` works directly without any API keys, thanks to Apple’s on-device speech recognition and the built-in iOS dictionary. When you need cloud-based accuracy or AI-powered word definitions, you can securely add the key for your chosen engine with a single tap right from within the app.


> **UI & Speech Languages:** The app interface is currently in **Turkish**; live speech recognition and PDF word tracking support **7 languages** (TR, EN, DE, FR, ES, IT, AR).

## 🎯 Why t'Lectio?

Designed to help you keep up with the speaker in lectures, 900+-seat auditoriums, seminars, or while reading long PDFs; to find the line you left off when you take your eyes off the text; and to ensure you don’t miss your turn when it comes:

- **Low-latency visual tracking:** A custom `CALayer` highlight layer running on `PDFKit` with zero annotation overhead and 3-second manual scroll protection.
- **Resistant to off-text speech:** It doesn’t lose track when the speaker steps outside the PDF to make a comment; it waits and automatically locks back onto the text when the speaker returns.
- **Large Amphitheater Mode (Distant-Audio Software Profile):** A one-tap profile activating distant-voice gain, echo suppression, wide phonetic recovery, and a 4-pulse trigger alert while restoring your previous settings when turned off (software profile verification; see `DEVICE_TEST_MATRIX.md` for scope).
- **Full support even for scanned PDFs:** Extracts a temporary on-device word and coordinate map via thermal- and battery-aware **Vision OCR** for live highlighting without modifying the original PDF or writing a permanent text layer.
- **Stays with you even when you’re in another app:** View the stream with the floating **Picture-in-Picture (PiP)** card in the background; when your name or trigger word is heard, return to the text with a single tap via vibration and a notification.

---

<a id="features"></a>
## ✨ Key Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Real-Time PDF Tracking</h3>
      Instantly highlights the spoken word on the PDF page, smoothly scrolls down the page, and reduces eye strain with line/region zoom.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 Speech Engines and Usage Limits</h3>
      Switch between <b>Apple (On-Device)</b>, <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure, and ElevenLabs</b>; a dedicated key screen for the selected engine and real-time quota/usage tracking.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Large Amphitheater Mode (Distant-Audio Profile)</h3>
      A dedicated mode independent of other settings: a distant voice profile for high-ceilinged, echo-prone halls, a 10-second trigger buffer, and automatic return to previous settings when turned off.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Smart Turn Alert</h3>
      Provides instant vibration, a notification, and optional Gemini context support when your name or specified trigger words are detected in both PDF text and off-PDF speech.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Customizable Tolerance</h3>
      Adapts to each speaker with letter confusion tolerance, phonetic pronunciation support, word-skipping protection, <b>Match Threshold</b>, and <b>Non-PDF Speech Delay</b> sliders.
    </td>
    <td width="50%" valign="top">
      <h3>✨ AI Word Meaning</h3>
      Displays the meaning, usage, and synonyms of the tapped word based on the sentence context on a card; saves it to the <b>Word Book</b> with a single tap.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Focus Mode and Theme Studio</h3>
      A distraction-free, typography-focused reading flow with visual previews of <b>Light / Sepia / Dark</b> reading modes and library themes, plus a built-in User Guide.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence and Backup</h3>
      Reading speed (WPM), session confidence score, skipped words, persistent reading history, and single-file <b>JSON</b> backup/restore for all data.
    </td>
  </tr>
</table>

---

<a id="architecture"></a>
## 🧭 System Architecture

```mermaid
flowchart LR
    A["🎙️ Microphone / Classroom & Amphitheater Audio"] --> B["ClassroomAudioProcessor<br/>Gain & Noise Suppression"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>On-Device"]
    C --> D2["Deepgram & 6 Cloud STT<br/>Live Streaming + Quota Tracking"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Auto-Scroll & Zoom"]
    E --> G["🔔 Turn Alert<br/>Vibration + Notification"]
    E --> H["🪟 Card View & Focus Mode"]

    style A fill:#0f172a,stroke:#38bdf8,color:#f8fafc
    style B fill:#1e293b,stroke:#64748b,color:#f8fafc
    style C fill:#1e293b,stroke:#6366f1,color:#f8fafc
    style D1 fill:#0c4a6e,stroke:#38bdf8,color:#e0f2fe
    style D2 fill:#312e81,stroke:#818cf8,color:#e0e7ff
    style E fill:#1e293b,stroke:#f59e0b,color:#fef3c7
    style F fill:#064e3b,stroke:#34d399,color:#d1fae5
    style G fill:#7c2d12,stroke:#fb923c,color:#ffedd5
    style H fill:#1e1b4b,stroke:#a78bfa,color:#ede9fe
```

---

<a id="screenshots"></a>
## 📱 Real App Screenshots (iPhone 15 · iOS 27.0)

> The top hero banner is an illustrative cover graphic; the 5 images below are **real application screenshots** captured during the December 22, 2026 physical hardware verification on **iPhone 15 (`iPhone15,4`) · iOS 27.0** (personal document names anonymized).

<table>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Focus Mode and Live Word Highlight" width="220"><br/>
      <b>Focus Mode &amp; Live Highlight</b><br/><sub>Real-time word tracking directly over the PDF</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Background PiP Mini Card" width="220"><br/>
      <b>Background PiP Mini Card</b><br/><sub>Live tracking and turn alerts while using another app</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="Reader and Live Telemetry HUD" width="220"><br/>
      <b>Reader &amp; Telemetry HUD</b><br/><sub>Live RAM, FPS, and word-matching latency monitor</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Speech Engine and Accessibility Settings" width="220"><br/>
      <b>Audio &amp; Accessibility Settings</b><br/><sub>9 speech engines and Large Amphitheater profile</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/device-benchmark-iphone15.jpg" alt="Built-in 4-Suite Device Benchmark" width="220"><br/>
      <b>Built-in 4-Suite Benchmark</b><br/><sub>500-word in-memory matching and PDFKit stress suite</sub>
    </td>
    <td align="center" width="33%">
      <b>Detailed Verification Logs</b><br/><sub><a href="DEVICE_TEST_MATRIX.md">DEVICE_TEST_MATRIX.md</a> · <a href="PRIVACY.md">PRIVACY.md</a></sub>
    </td>
  </tr>
</table>

---

<a id="comparison"></a>
## ⚙️ Voice Engines and Tolerance Profiles

| Speech Engine | Mode | API Key | Key Advantage |
| :--- | :--- | :---: | :--- |
| **Apple Next-Gen (`SpeechAnalyzer`, iOS 26+)** | On-device (downloads locale model from Apple on first use if missing; offline once installed) | Not required | Zero API setup, offline-first |
| **Apple Classic (`SFSpeechRecognizer`)** | On-device when supported; may fall back to Apple Cloud otherwise (45s rotation) | Not required | Broad iOS 18+ compatibility |
| **Deepgram Nova-3** | Real-time WebSocket | Required | Low latency, keyterm prompting |
| **Speechmatics** | Real-time WebSocket (EU) | Required | Strong accent and noisy-room accuracy |
| **AssemblyAI (3.7 Realtime)** | Real-time WebSocket | Required | Fast streaming setup |
| **Google Cloud STT** | Live audio stream (`X-Goog-Api-Key`) | Required | Broad language coverage & Cloud integration |
| **Gladia (EU Server)** | Live V2 WebSocket (EU) | Required | European endpoint and multilingual streaming |
| **Azure AI Speech** | Live audio stream (region-selectable) | Required | Region selection and enterprise language support |
| **ElevenLabs Scribe** | Real-time WebSocket | Required | One-tap in-app credit check |

> **Pricing & Quota Note (Last checked: Dec 23, 2026):** Because provider free credits and hourly rates change over time, detailed cost estimates are maintained in the [GitHub Wiki — Speech Engines and Cost Analysis](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Speech-Engines-and-Cost-Analysis) (Wiki: 30 pages — 10 TR / 10 EN / 10 ES).

<details>
<summary><b>🎚️ View Pronunciation and Tolerance Profiles</b></summary>
<br/>

| Profile | Match Threshold | Word Skipping | Who Is It For? |
| :--- | :---: | :---: | :--- |
| **Standard** | Balanced (~80%) | Single-word preservation | Clear and fluent reading environments |
| **Adaptive** | Custom (65%–92%) | 1–4 words (adjustable) | For those who want to set their own threshold and delay settings |
| **Maximum Support** | Flexible | Up to 4 words | Challenging pronunciation, distant speech, or fast-talking speakers |

</details>

---

## 🧰 Technology Stack

<div align="center">

![SwiftUI](https://img.shields.io/badge/SwiftUI-0D96F6?style=flat-square&logo=swift&logoColor=white)
![PDFKit](https://img.shields.io/badge/PDFKit-1C1C1E?style=flat-square&logo=apple&logoColor=white)
![AVFoundation](https://img.shields.io/badge/AVFoundation-2563EB?style=flat-square&logo=apple&logoColor=white)
![Vision OCR](https://img.shields.io/badge/Vision_OCR-0F766E?style=flat-square&logo=apple&logoColor=white)
![Cloud STT](https://img.shields.io/badge/7_Cloud_STT-13EF93?style=flat-square&logoColor=black)
![Gemini](https://img.shields.io/badge/Gemini_API-4285F4?style=flat-square&logo=google&logoColor=white)
![Keychain](https://img.shields.io/badge/iOS_Keychain-10B981?style=flat-square&logo=apple&logoColor=white)
![XcodeGen](https://img.shields.io/badge/XcodeGen-6366F1?style=flat-square)
![CodeQL](https://img.shields.io/badge/CodeQL-2088FF?style=flat-square&logo=github&logoColor=white)

</div>

---

## 📂 Project Structure

<details>
<summary><b>📁 Expand the entire directory and module tree</b></summary>

```text
t-Lectio/
├── .github/
│   ├── workflows/
│   │   ├── build-ios.yml            # XcodeGen 2.42.0 + xcodebuild CI, PDFTakipTests, and unsigned .ipa build
│   │   ├── codeql.yml               # Weekly (Sunday 03:00 UTC) + manual static security analysis
│   │   └── docs-check.yml           # Markdown, link, anchor, and 3-language README parity checks
│   ├── ISSUE_TEMPLATE/              # Bug report and feature request forms
│   └── PULL_REQUEST_TEMPLATE.md     # Pull request verification checklist
├── project.yml                      # XcodeGen target and build configuration
├── CHANGELOG.md                     # Release history (1.0.0, 1.0.1 pre-releases)
├── CODE_OF_CONDUCT.md               # Community Code of Conduct (Contributor Covenant 2.1)
├── CONTRIBUTING.md                  # Contributor and developer guide
├── DEVICE_TEST_MATRIX.md            # Physical device verification matrix (iPhone 15 · iOS 27.0)
├── LICENSE                          # MIT License
├── PRIVACY.md                       # Privacy policy, Keychain, and data flow
├── SECURITY.md                      # Security policy (1.0.x pre-release)
├── SUPPORT.md                       # Support and Help Center
├── PDFTakip/
│   ├── App/                         # Application entry point (PDFTakipApp)
│   ├── Audio/                       # Classroom audio processing, Apple STT, Deepgram & 6 Cloud STT, PiP
│   ├── Core/                        # Matcher, normalization, OCR, PDF extractor, AI, Keychain, quota tracking
│   ├── Models/                      # AppSettings, WordToken, library, and session models
│   ├── ViewModels/                  # ReaderViewModel and modular extensions
│   ├── Views/                       # Reader, Focus Mode, Library, Word Book, Settings
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 15 unit test suites (108 func test* methods)
└── PDFTakipUITests/                 # 1 UI automation test suite (5 func test* methods)
```

</details>

---

<a id="setup"></a>
## 🚀 Installation and Compilation

### Prerequisites

- **macOS** and **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Quick Start

```bash
# 1. Clone the repository
git clone https://github.com/thunderfwq-netizen/t-Lectio.git
cd t-Lectio

# 2. Create the Xcode project
xcodegen generate

# 3. Open and run with Xcode
open PDFTakip.xcodeproj
```

### Optional Cloud Keys and Spending Limit

Go to the redesigned **Settings → Services & API** screen within the app:

- View your live **Connection Status** at a glance across three compact status tiles: **Speech Engine**, **Word AI (Gemini)**, and **Turn AI**.
- Configure the selected cloud speech engine inside its collapsible **iOS Keychain** card with one-tap **Paste**, and track estimated `$` spend, remaining free minutes, custom spending alerts, and live ElevenLabs credit balance in the **Usage & Quota** meter.
- Manage **Google Gemini**, **Groq (~180 ms)**, and **Cloudflare Workers AI** keys in clean accordion provider cards, with a live **Active Failover Chain** (`Groq → Cloudflare → Gemini`) for turn alerts and optional contextual word explanations.

> [!IMPORTANT]
> API keys are never written to the source code or the `Info.plist` file; they are stored only in the device’s encrypted **iOS Keychain**.

### CI/CD (GitHub Actions)

`.github/workflows/build-ios.yml` runs on code `push` (`main`/`master`), `pull_request`, and `v*` tags (excluding `**.md`, `LICENSE`, and `.gitignore` via `paths-ignore`), generating the project with pinned `XcodeGen 2.42.0`, running `PDFTakipTests`, and packaging an unsigned `tLectio.ipa` + `.sha256`. `.github/workflows/docs-check.yml` validates Markdown, links, anchors, and README parity on documentation/asset changes, while `.github/workflows/codeql.yml` runs weekly (Sunday 03:00 UTC) and on manual dispatch.

---

<a id="tests"></a>
## 🧪 Testing and Quality Assurance

<details>
<summary><b>✅ 15 Unit Test Suites (108 Test Methods) + UI Tests (5 Methods)</b></summary>
<br/>

| Category | Test Suites |
| :--- | :--- |
| **Matching & Language** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Real-Time Tracking** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Audio, Network & Robustness** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests`, `PartialGuardAndCloudSTTTests` |
| **Application & Persistence** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests`, `PDFExtractorTests` |
| **UI Automation** | `PDFTakipUITests` |

</details>

### Physical Device Verification (iPhone 15 · iOS 27.0 — Dec 22, 2026)

Verified on physical **iPhone 15 (`iPhone15,4`)** hardware — **18/19 PASSED, 1 PARTIAL** (full matrix: [`DEVICE_TEST_MATRIX.md`](DEVICE_TEST_MATRIX.md)):

| Scenario | Verified Hardware Metrics | Status |
| :--- | :--- | :---: |
| **Built-in 4-Suite Benchmark** | 500/500 sequential match avg `0.011 ms` (P95 `0.016 ms`), `22/22` corrupted/accented, 10-page PDFKit `60.8 ms` (`+1.2 MB`), `60 FPS`, UI `0.00 ms` | **PASSED** |
| **25-Min Background + PiP (Active Game)** | 316-page / 99,471-word Deepgram session; 0 crashes, `136.4 → 143.8 MB` (`+7.4 MB` delta, peak `236 MB`), `60 FPS`, thermal `Normal` | **PASSED** |
| **Airplane Mode → Fallback → Auto-Recovery** | Smooth offline Apple fallback and automatic Deepgram recovery (`129.5 → 121.5 MB`, `0 MB` delta, `60 FPS`) | **PASSED** |
| **Siri / Call / Bluetooth & Turn Alert** | Auto-recovery after Siri & incoming calls, live Bluetooth headset switch, background PiP turn alert + local notification | **PASSED** |
| **400-Page Stress, OCR & JSON Backup** | 50+ MB dual-column (peak `177 → 109.9 MB`), 301+199p OCR (peak `227.7 → 123 MB`), JSON backup/restore + Gemini card | **PASSED** |
| **Multi-Cloud STT & `X-Goog-Api-Key`** | Deepgram EU live + instant on-device fallback on Google Cloud 403 verified; billed Google Cloud stream requires a card-enabled account | **PARTIAL** |

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

CI runs the `PDFTakipTests` unit test suite (15 files / 108 methods) and mandatory quality gates (`try!`/`as!`, basic regex secret check, `plutil -lint`) on non-doc code pushes/PRs (`PDFTakipUITests` runs locally in Simulator). `.swiftformat` and `.swiftlint.yml` configs are provided for local developer checks (not currently automated in CI); static security scanning runs via `codeql.yml` weekly (Sunday 03:00 UTC) and on manual dispatch.

---

<a id="privacy"></a>
## 🔒 Privacy and Security

- **Zero Embedded Secrets:** All API keys are stored exclusively in the encrypted **iOS Keychain** (`ThisDeviceOnly`) and excluded from JSON backups.
- **Offline-First Core:** PDF files, Vision OCR, and the built-in iOS dictionary run locally on-device. Apple Next-Gen (`SpeechAnalyzer`) downloads a locale model from Apple only if not yet installed and runs offline afterward; Apple Classic (`SFSpeechRecognizer`) may fall back to Apple Cloud when on-device recognition is unsupported.
- **Transparent Data Flow (Cloud STT & AI):** When you opt into a cloud speech engine (Deepgram, Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech, or ElevenLabs), live microphone audio is streamed directly to your selected third-party provider using your own API key. AI word explanations send only the selected word and surrounding sentence context when explicitly requested. `PrivacyInfo.xcprivacy` is included in the project. See [`PRIVACY.md`](PRIVACY.md) for the complete data-flow and privacy policy.

---

<div align="center">

**t'Lectio** — *Listens, tracks, and prevents you from missing your turn.* · [MIT License](LICENSE) · [Privacy](PRIVACY.md) · [Support](SUPPORT.md) · [GitHub Wiki (30 Pages)](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home)

</div>
