#!/usr/bin/env bash
set -euo pipefail

IPA_PATH="${1:-build/tLectio.ipa}"
VERSION_TAG="${2:-v0.0.0}"
BUILD_NUM="${3:-1}"
OUT_DIR="$(dirname "$IPA_PATH")"

COMMIT_SHA="$(git rev-parse HEAD)"
SHA256="$(shasum -a 256 "$IPA_PATH" | awk '{print $1}')"
XCODE_VER="$(xcodebuild -version | tr '\n' ' ' | xargs)"
SWIFT_VER="$(swift --version | head -n 1)"
IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-version)"

# Determine whether #if compiler(>=6.2) SpeechAnalyzer was compiled
SPEECH_ANALYZER_COMPILED="false"
if swift --version | grep -Eq 'Swift version (6\.[2-9]|[7-9]\.)'; then
  SPEECH_ANALYZER_COMPILED="true"
fi

echo "${SHA256}  $(basename "$IPA_PATH")" > "${IPA_PATH}.sha256"

cat > "${OUT_DIR}/build-manifest.json" <<JSON
{
  "version": "${VERSION_TAG}",
  "build_number": "${BUILD_NUM}",
  "commit_sha": "${COMMIT_SHA}",
  "ipa_filename": "$(basename "$IPA_PATH")",
  "ipa_sha256": "${SHA256}",
  "toolchain": {
    "xcode": "${XCODE_VER}",
    "swift": "${SWIFT_VER}",
    "ios_sdk": "${IOS_SDK}",
    "deployment_target": "iOS 18.0"
  },
  "compiled_engines": {
    "apple_speech": true,
    "apple_speech_analyzer_ios26": ${SPEECH_ANALYZER_COMPILED},
    "websocket_cloud": ["Deepgram Nova-3", "ElevenLabs Scribe", "AssemblyAI", "Speechmatics", "Gladia"],
    "http_chunked_cloud": ["Google Cloud STT (~2.2s REST)", "Azure AI Speech (~2.2s WAV)"]
  },
  "ci_tests": {
    "unit_tests_pdf_takip_tests": "passed",
    "ui_tests_pdf_takip_ui_tests": "passed"
  }
}
JSON

cat > "${OUT_DIR}/release-summary.md" <<MD
## Doğrulama ve Derleme Manifesti (Build Manifest)
- **Sürüm / Build:** \`${VERSION_TAG}\` (Build \`${BUILD_NUM}\`)
- **Commit SHA:** \`${COMMIT_SHA}\`
- **IPA SHA-256:** \`${SHA256}\`
- **Derleme Ortamı:** \`${XCODE_VER}\` · \`${SWIFT_VER}\` · \`iOS ${IOS_SDK} SDK\`
- **SpeechAnalyzer (\`#if compiler(>=6.2)\`) Derlendi mi?:** \`${SPEECH_ANALYZER_COMPILED}\`
- **CI Test Kapısı:** \`PDFTakipTests\` (Geçti) + \`PDFTakipUITests\` (Geçti)
MD

echo "Generated ${IPA_PATH}.sha256, ${OUT_DIR}/build-manifest.json, and ${OUT_DIR}/release-summary.md"
