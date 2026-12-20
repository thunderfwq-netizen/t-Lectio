<div align="center">

<img alt="t'Lectio — Real-Time Voice-Driven PDF Reading Assistant" src=".github/assets/hero-dark.png" width="100%">

<br/>
<br/>

**[🇹🇷 Türkçe](README.md)** &nbsp;·&nbsp; **🇬🇧 English** &nbsp;·&nbsp; **[🇪🇸 Español](README.es.md)**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Cloud%20Engines-0EA5E9?style=for-the-badge)](#comparison)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Features](#features)** &nbsp;·&nbsp;
**[Architecture](#architecture)** &nbsp;·&nbsp;
**[Engines & Profiles](#comparison)** &nbsp;·&nbsp;
**[Setup](#setup)** &nbsp;·&nbsp;
**[Tests](#tests)** &nbsp;·&nbsp;
**[Privacy](#privacy)**

</div>

---

> [!TIP]
> **Start offline with zero setup:** `t'Lectio` works out of the box with Apple On-Device Speech Recognition and the built-in iOS dictionary — no API key required. Whenever you want cloud-grade accuracy or AI word explanations, you can securely add keys for your chosen engine right inside the app.

## 🎯 Why t'Lectio?

Built for lectures, 900+ seat amphitheaters, seminars, and long PDF reading sessions so you never lose your line when you look away — and never miss your turn when called on:

- **Millisecond-level visual tracking:** Custom `CALayer` highlight overlay on top of `PDFKit` with zero annotation overhead and a 3-second manual scroll guard.
- **Resilient to off-text speech:** When the speaker digresses from the PDF to explain a concept, tracking holds steady and automatically re-locks as soon as they return to the text.
- **Large Amphitheater Mode (900+ Seats):** A standalone toggleable special mode tuned for high-ceiling, echoing halls — activates ultra-distant audio gain, echo resilience, a 10-second trigger buffer, and 4-pulse vibration alerts, restoring your previous personal settings when turned off.
- **Full support for scanned PDFs:** Automatically turns image-only documents into searchable text with a thermal- and battery-aware **Vision OCR** pipeline.
- **Stays with you across apps:** Keep following via the floating **Mini Card (PiP)** while using other apps, and jump right back with haptic and notification alerts when your name or trigger keyword is spoken.

---

<a id="features"></a>
## ✨ Key Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Real-Time PDF Tracking</h3>
      Highlights each spoken word live on the PDF page, smoothly scrolls as reading progresses, and supports line/region zoom to reduce eye strain.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 Speech Engines &amp; Spend Limit</h3>
      Switch between <b>Apple (On-Device)</b> and <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure, and ElevenLabs</b> — with a clean single-engine key screen and live quota/spend tracking.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Large Amphitheater Mode (900+ Seats)</h3>
      Independent special mode for reverberant lecture halls: ultra-distant capture, phonetic rescue, expanded cue words, and one-tap revert to your saved settings.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Smart Turn &amp; Name Alerts</h3>
      Detects your name or custom trigger words both inside PDF reading and during off-text speech, delivering instant haptics, notifications, and optional Gemini context assist.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Customizable Speech Tolerance</h3>
      Fine-tune letter confusion handling, phonetic matching, word-skip resilience, <b>Match Threshold</b>, and <b>Off-Text Speech Delay</b> with clean native sliders.
    </td>
    <td width="50%" valign="top">
      <h3>✨ AI Contextual Word Meanings</h3>
      Tap any word to inspect its context-aware definition, usage, and synonyms in a sleek card, and save it to your <b>Vocabulary Notebook</b> with one tap.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Focus Mode &amp; Theme Studio</h3>
      Distraction-free typography view, live-preview <b>Light / Sepia / Dark</b> themes for both Reader and Library, plus an interactive built-in <b>Settings Guide</b>.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence &amp; Backup</h3>
      Tracks reading pace (WPM), match confidence, skipped words, persistent session history, and single-file <b>JSON backup / restore</b> for all your data.
    </td>
  </tr>
</table>

---

<a id="architecture"></a>
## 🧭 System Architecture

```mermaid
flowchart LR
    A["🎙️ Microphone / Classroom & Hall Audio"] --> B["ClassroomAudioProcessor<br/>Gain & Noise Suppression"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>On-Device"]
    C --> D2["Deepgram & 6 Cloud STT<br/>Live Stream + Quota Meter"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Auto-Scroll & Zoom"]
    E --> G["🔔 Turn Alert<br/>Haptics + Notification"]
    E --> H["🪟 Mini Card (PiP) & Focus Mode"]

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

<a id="comparison"></a>
## ⚙️ Speech Engines & Tolerance Profiles

| Speech Engine | Mode | Free Tier / Credit | Key Strength |
| :--- | :--- | :--- | :--- |
| **Apple SpeechAnalyzer / Classic** | On-Device (Offline) | Unlimited free | Zero API setup, maximum privacy |
| **Deepgram Nova-3 (Pro)** | Real-time WebSocket | $200 one-time credit (~690 hrs) | Ultra-low latency, document keyterm boosting |
| **Speechmatics (Linden/Melia)** | Real-time WebSocket (EU) | $100 one-time credit (~330–500 hrs) | Strong accent and noisy-room accuracy |
| **AssemblyAI (3.7 Realtime)** | Real-time WebSocket | $50 one-time credit (~166 hrs) | Quick setup with no credit card required |
| **Google Cloud STT** | Live audio streaming | 60 min/mo + $300 new-account credit (~312 hrs) | Broad language coverage and GCP integration |
| **Gladia (EU Server)** | Live V2 WebSocket (EU) | €50 free credit (~73–130 hrs) | EU-hosted servers and smooth multilingual support |
| **Azure AI Speech** | Live audio streaming (Region) | 5 hrs/mo free (F0 tier) | Renews automatically every month |
| **ElevenLabs Scribe** | Real-time WebSocket | 10,000 credits/mo (~25–30 min/mo) | One-tap live credit balance check inside the app |

<details>
<summary><b>🎚️ View Speech Tolerance Profiles</b></summary>
<br/>

| Profile | Match Threshold | Word Skip Guard | Best For |
| :--- | :---: | :---: | :--- |
| **Standard** | Balanced (~80%) | Single-word guard | Clear, steady reading environments |
| **Adaptive** | Custom (65% – 92%) | 1 – 4 words (adjustable) | Users who want custom thresholds and delays |
| **Maximum Support** | Flexible | Up to 4 words | Challenging pronunciation, distant speakers, or fast pace |

</details>

---

## 🧰 Tech Stack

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
<summary><b>📁 Expand full directory and module tree</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # XcodeGen + xcodebuild CI & unsigned .ipa build
│   └── codeql.yml                   # Automated static security analysis
├── project.yml                      # XcodeGen target & build configuration
├── PDFTakip/
│   ├── App/                         # App entry point (PDFTakipApp)
│   ├── Audio/                       # Classroom audio DSP, Apple STT, Deepgram & 6 Cloud STT, PiP
│   ├── Core/                        # Matcher, normalizer, OCR, PDF extractor, AI, Keychain, Quota store
│   ├── Models/                      # AppSettings, WordToken, library & session models
│   ├── ViewModels/                  # ReaderViewModel and modular extensions
│   ├── Views/                       # Reader, Focus Mode, Library, Vocabulary, Settings
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 13 comprehensive unit & reliability test suites
└── PDFTakipUITests/                 # UI automation test suite
```

</details>

---

<a id="setup"></a>
## 🚀 Setup & Build

### Prerequisites

- **macOS** with **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Quick Start

```bash
# 1. Clone the repository
git clone <repo-url>
cd PDFTakip

# 2. Generate the Xcode project
xcodegen generate

# 3. Open in Xcode and run
open PDFTakip.xcodeproj
```

### Optional Cloud Keys & Spend Limits

Open **Settings → Connections, Keys & Demo** inside the app to:

- Launch the official API key console for your selected engine with one tap and paste your key directly into **iOS Keychain** (only the currently selected engine's key field is shown).
- Monitor live listening minutes, estimated `$` spend, free-tier progress, and custom spending alert caps — plus live credit lookup for ElevenLabs.
- Optionally add a **Gemini API Key** for contextual word definitions and AI-assisted turn alerts.

> [!IMPORTANT]
> API keys are never hardcoded or stored in `Info.plist`; they live exclusively in the device's encrypted **iOS Keychain**.

### CI/CD (GitHub Actions)

`.github/workflows/build-ios.yml` automatically generates the project with `XcodeGen`, runs the test suite, and packages an unsigned `.ipa` artifact on every `push` and `pull_request`.

---

<a id="tests"></a>
## 🧪 Testing & Quality Assurance

<details>
<summary><b>✅ 13 Unit Test Suites + UI Tests</b></summary>
<br/>

| Category | Test Suites |
| :--- | :--- |
| **Matching & Language** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Real-Time Tracking** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Audio, Network & Resilience** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests` |
| **App & Persistence** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests` |
| **UI Automation** | `PDFTakipUITests` |

</details>

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Code style is enforced with `.swiftformat` and `.swiftlint.yml`, while security scanning runs continuously via `codeql.yml`.

---

<a id="privacy"></a>
## 🔒 Privacy & Security

- **Zero Embedded Secrets:** API keys stay strictly inside the local device `Keychain`.
- **Offline-First Architecture:** Apple On-Device Speech Recognition and the system dictionary require no internet connection.
- **Transparent Data Flow:** AI word lookup only sends the selected word and its sentence context when explicitly enabled by the user, fully declared in `PrivacyInfo.xcprivacy`.

---

<div align="center">

**t'Lectio** — *Listens, follows along, and never lets you miss your turn.*

</div>
