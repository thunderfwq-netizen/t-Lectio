&lt;div align=&quot;center&quot;&gt;

&lt;picture&gt;
  &lt;source media=&quot;(prefers-color-scheme: dark)&quot; srcset=&quot;.github/assets/hero-dark-en.png&quot;&gt;
  &lt;source media=&quot;(prefers-color-scheme: light)&quot; srcset=&quot;.github/assets/hero-light-en.png&quot;&gt;
  &lt;img alt=&quot;t&#39;Lectio — Real-Time Audio-Based PDF Reading Assistant&quot; src=&quot;.github/assets/hero-dark-en.png&quot; width=&quot;100%&quot;&gt;
&lt;/picture&gt;

<br/>

<br/>

**[&lt;img src=&quot;.github/assets/flag-tr.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;TR&quot;&gt; Türkçe](https://github.com/thunderfwq-netizen/t-Lectio)** &nbsp;·&nbsp; **&lt;img src=&quot;.github/assets/flag-gb.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;EN&quot;&gt; English** &nbsp;·&nbsp; **[&lt;img src=&quot;.github/assets/flag-es.svg&quot; width=&quot;18&quot; height=&quot;12&quot; alt=&quot;ES&quot;&gt; Español](README.es.md)**

<br/>

[iOS](https://www.google.com/search?q=https%3A%2F%2Fdeveloper.apple.com%2Fios%2F)
[Swift](https://www.google.com/search?q=https%3A%2F%2Fswift.org)
[SwiftUI](https://www.google.com/search?q=https%3A%2F%2Fdeveloper.apple.com%2Fxcode%2Fswiftui%2F)
[](#comparison)
[AI](https://www.google.com/search?q=https%3A%2F%2Fai.google.dev)
[CI](https://www.google.com/search?q=.github%2Fworkflows%2Fbuild-ios.yml)
[License: MIT](https://www.google.com/search?q=LICENSE)

<br/>

**[Features](#features)** &nbsp;·&nbsp;
**[How It Works](#architecture)** &nbsp;·&nbsp;
**[Engine & Profiles](#comparison)** &nbsp;·&nbsp;
**[Setup](#setup)** &nbsp;·&nbsp;
**[Tests](#tests)** &nbsp;·&nbsp;
**[Privacy](#privacy)**

 · [MIT License](https://www.google.com/search?q=LICENSE) · [GitHub Wiki (30 Pages)](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home)

&lt;/div&gt;

---

> [!TIP]
> **Get started offline with zero setup:** `t'Lectio` works directly without any API keys, thanks to Apple’s on-device speech recognition and the built-in iOS dictionary. When you need cloud-based accuracy or AI-powered word definitions, you can securely add the key for your chosen engine with a single tap right from within the app.


> **UI & Speech Languages:** The app interface is currently in **Turkish**; live speech recognition and PDF word tracking support **7 languages** (TR, EN, DE, FR, ES, IT, AR).

## 🎯 Why t'Lectio?

Designed to help you keep up with the speaker in lectures, 900+-seat auditoriums, seminars, or while reading long PDFs; to find the line you left off when you take your eyes off the text; and to ensure you don’t miss your turn when it comes:

- **Low-latency visual tracking:** A custom `CALayer` highlight layer running on `PDFKit` with zero annotation overhead and 3-second manual scroll protection.
- **Resistant to off-text speech:** It doesn’t lose track when the speaker steps outside the PDF to make a comment; it waits and automatically locks back onto the text when the speaker returns.
- **Large Auditorium Mode (900+ People):** A special mode that can be turned on and off with a single button; it activates distant voice detection, echo suppression, extensive phonetic recovery, and a powerful 4-pulse trigger alert, and restores your personal settings when turned off.
- **Full support even for scanned PDFs:** Makes documents without a text layer instantly searchable using the **Vision OCR** engine, which is sensitive to thermal and battery conditions.
- **Stays with you even when you’re in another app:** View the stream with the floating **Picture-in-Picture (PiP)** card in the background; when your name or trigger word is heard, return to the text with a single tap via vibration and a notification.

---

&lt;a id=&quot;features&quot;&gt;&lt;/a&gt;
## ✨ Key Features

&lt;table&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎯 Real-Time PDF Tracking&lt;/h3&gt;
      Instantly highlights the spoken word on the PDF page, smoothly scrolls down the page, and reduces eye strain with line/region zoom.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎙️ 9 Speech Engines and Usage Limits&lt;/h3&gt;
      Switch between &lt;b&gt;Apple (On-Device)&lt;/b&gt;, &lt;b&gt;Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure, and ElevenLabs&lt;/b&gt;; a dedicated key screen for the selected engine and real-time quota/usage tracking.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🏛️ Large Amphitheater Mode (Distant-Audio Profile)&lt;/h3&gt;
      A dedicated mode independent of other settings: a distant voice profile for high-ceilinged, echo-prone halls, a 10-second trigger buffer, and automatic return to previous settings when turned off.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🔔 Smart Turn Alert&lt;/h3&gt;
      Provides instant vibration, a notification, and optional Gemini context support when your name or specified trigger words are detected in both PDF text and off-PDF speech.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;🎚️ Customizable Tolerance&lt;/h3&gt;
      Adapts to each speaker with letter confusion tolerance, phonetic pronunciation support, word-skipping protection, &lt;b&gt;Match Threshold&lt;/b&gt;, and &lt;b&gt;Non-PDF Speech Delay&lt;/b&gt; sliders.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;✨ AI Word Meaning&lt;/h3&gt;
      Displays the meaning, usage, and synonyms of the tapped word based on the sentence context on a card; saves it to the &lt;b&gt;Word Book&lt;/b&gt; with a single tap.
    &lt;/td&gt;
  &lt;/tr&gt;
  &lt;tr&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;📖 Focus Mode and Theme Studio&lt;/h3&gt;
      A distraction-free, typography-focused reading flow with visual previews of &lt;b&gt;Light / Sepia / Dark&lt;/b&gt; reading modes and library themes, plus a built-in User Guide.
    &lt;/td&gt;
    &lt;td width=&quot;50%&quot; valign=&quot;top&quot;&gt;
      &lt;h3&gt;📊 t&#39;Lectio Intelligence and Backup&lt;/h3&gt;
      Reading speed (WPM), session confidence score, skipped words, persistent reading history, and single-file &lt;b&gt;JSON&lt;/b&gt; backup/restore for all data.
    &lt;/td&gt;
  &lt;/tr&gt;
&lt;/table&gt;

---

&lt;a id=&quot;architecture&quot;&gt;&lt;/a&gt;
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

&lt;a id=&quot;comparison&quot;&gt;&lt;/a&gt;
## ⚙️ Voice Engines and Tolerance Profiles

| Speech Engine | Mode | API Key | Key Advantage |
| :--- | :--- | :---: | :--- |
| **Apple Next-Gen / Classic** | On-device (Classic falls back to Apple Cloud if unsupported; 45s rotation) | Not required | Zero API setup, offline-first privacy |
| **Deepgram Nova-3** | Real-time WebSocket | Required | Low latency, keyterm prompting |
| **Speechmatics** | Real-time WebSocket (EU) | Required | Strong accent and noisy-room accuracy |
| **AssemblyAI (3.7 Realtime)** | Real-time WebSocket | Required | Fast streaming setup |
| **Google Cloud STT** | Live audio stream (`X-Goog-Api-Key`) | Required | Broad language coverage & Cloud integration |
| **Gladia (EU Server)** | Live V2 WebSocket (EU) | Required | European endpoint and multilingual streaming |
| **Azure AI Speech** | Live audio stream (region-selectable) | Required | Region selection and enterprise language support |
| **ElevenLabs Scribe** | Real-time WebSocket | Required | One-tap in-app credit check |

> **Pricing & Quota Note (Last checked: Dec 23, 2026):** Because provider free credits and hourly rates change over time, detailed cost estimates are maintained in the [GitHub Wiki — Speech Engines and Cost Analysis](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Speech-Engines-and-Cost-Analysis) (Wiki: 30 pages — 10 TR / 10 EN / 10 ES).

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;🎚️ View Pronunciation and Tolerance Profiles&lt;/b&gt;&lt;/summary&gt;
<br/>

| Profile | Match Threshold | Word Skipping | Who Is It For? |
| :--- | :---: | :---: | :--- |
| **Standard** | Balanced (~80%) | Single-word preservation | Clear and fluent reading environments |
| **Adaptive** | Custom (65%–92%) | 1–4 words (adjustable) | For those who want to set their own threshold and delay settings |
| **Maximum Support** | Flexible | Up to 4 words | Challenging pronunciation, distant speech, or fast-talking speakers |

&lt;/details&gt;

---

## 🧰 Technology Stack

&lt;div align=&quot;center&quot;&gt;











&lt;/div&gt;

---

## 📂 Project Structure

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;📁 Expand the entire directory and module tree&lt;/b&gt;&lt;/summary&gt;

```text
t-Lectio/
├── .github/
│   ├── workflows/
│   │   ├── build-ios.yml                # XcodeGen + xcodebuild for CI and unsigned .ipa generation
│   │   └── codeql.yml                   # Automatic static security analysis
├── project.yml                      # XcodeGen target and build configuration
├── LICENSE                          # MIT License
├── SECURITY.md                      # Security policy (1.0.x pre-release)
├── CONTRIBUTING.md                  # Contributor guide
├── DEVICE_TEST_MATRIX.md            # Physical device verification matrix
├── PDFTakip/
│   ├── App/                         # Application entry point (PDFTakipApp)
│   ├── Audio/                       # Classroom audio processing, Apple STT, Deepgram & 6 Cloud STT, PiP
│   ├── Core/                        # Matcher, normalization, OCR, PDF extractor, AI, Keychain, quota tracking
│   ├── Models/                      # AppSettings, WordToken, library, and session models
│   ├── ViewModels/                  # ReaderViewModel and modular extensions
│   ├── Views/                       # Reader, Focus Mode, Library, Word Book, Settings
│   └── Resources/                   # Info.plist & PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # A comprehensive package of 15 unit and robustness tests
└── PDFTakipUITests/                 # UI automation tests
```

&lt;/details&gt;

---

&lt;a id=&quot;setup&quot;&gt;&lt;/a&gt;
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

The `.github/workflows/build-ios.yml` workflow builds the project with `XcodeGen` on every `push` and `pull_request`, verifies the test packages, and automatically generates a distribution-ready, unsigned `.ipa` package.

---

&lt;a id=&quot;tests&quot;&gt;&lt;/a&gt;
## 🧪 Testing and Quality Assurance

&lt;details&gt;
&lt;summary&gt;&lt;b&gt;✅ 15 Unit Test Suites + UI Tests&lt;/b&gt;&lt;/summary&gt;
<br/>

| Category | Test Suites |
| :--- | :--- |
| **Matching & Language** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Real-Time Tracking** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Audio, Network & Robustness** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests`, `PartialGuardAndCloudSTTTests` |
| **Application & Persistence** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests`, `PDFExtractorTests` |
| **UI Automation** | `PDFTakipUITests` |

&lt;/details&gt;

### Physical Device Verification (iPhone 15 · iOS 27.0 — Dec 22, 2026)

Verified on physical **iPhone 15 (`iPhone15,4`)** hardware — **18/19 PASSED, 1 PARTIAL** (full matrix: [DEVICE\_TEST\_MATRIX.md](https://www.google.com/search?q=DEVICE_TEST_MATRIX.md)):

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

CI runs the `PDFTakipTests` unit test suite on every push (`PDFTakipUITests` is available for local / opt-in simulator runs). Code style is enforced using `.swiftformat` and `.swiftlint.yml` rules; security checks are automatically run via `codeql.yml`.

---

&lt;a id=&quot;privacy&quot;&gt;&lt;/a&gt;
## 🔒 Privacy and Security

- **Zero Embedded Secrets:** All API keys are stored exclusively in the encrypted **iOS Keychain** (`ThisDeviceOnly`) and excluded from JSON backups.
- **Offline-First Core:** PDF files, Vision OCR, Apple on-device speech recognition, and the built-in iOS dictionary require no internet connection.
- **Transparent Data Flow (Cloud STT & AI):** When you opt into a cloud speech engine (Deepgram, Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech, or ElevenLabs), live microphone audio is streamed directly to your selected third-party provider using your own API key. AI word explanations send only the selected word and surrounding sentence context when explicitly requested. `PrivacyInfo.xcprivacy` is included in the project.

---

&lt;div align=&quot;center&quot;&gt;

**t'Lectio** — *Listens, tracks, and prevents you from missing your turn.* · [MIT License](https://www.google.com/search?q=LICENSE) · [GitHub Wiki (30 Pages)](https://github.com/thunderfwq-netizen/t-Lectio/wiki/EN-Home)

&lt;/div&gt;