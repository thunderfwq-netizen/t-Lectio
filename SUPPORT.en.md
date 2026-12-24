# Support & Troubleshooting Guide

## Common Issues & Quick Fixes
1. **Words cannot be selected or highlighted on a scanned PDF:**
   - Image-based PDFs are processed on-device with Apple Vision OCR. Wait for the top OCR preparation bar to finish—your original PDF file is never modified.
2. **Apple Speech does not work offline:**
   - Open iOS *Settings > General > Keyboard > Dictation Languages* and confirm your language pack is downloaded. Depending on iPhone model and language, iOS may still require a network connection.
3. **Cloud speech engine fails to connect or feels delayed:**
   - Verify your API key (plus region code for Azure) under *Settings > Services & API*.
   - **Google Cloud STT** and **Azure AI Speech** send ~2.2s HTTP chunks rather than continuous WebSocket streams. For lower-latency streaming, use **Deepgram Nova-3** or **Speechmatics**.
4. **AI Word Meaning does not respond:**
   - Contextual word definitions (`AIWordMeaningService`) use **Google Gemini API only**. Without a Gemini key, the built-in iOS dictionary remains available offline.
5. **Picture-in-Picture (PiP) card does not appear:**
   - Ensure *Settings > General > Picture in Picture > Start PiP Automatically* is enabled on your iPhone.
6. **Verify your IPA download (SHA-256):**
   - Check integrity against the release files (`shasum -a 256 -c tLectio.ipa.sha256`) and inspect `build-manifest.json`.

## Reporting a Bug
Please include your iPhone model, iOS version, app version/build number (or Commit SHA from `build-manifest.json`), active speech engine, and short reproduction steps.
