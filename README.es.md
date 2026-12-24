<div align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-es.png">
<source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-es.png">
<img alt="t'Lectio — Seguimiento de PDF por voz en tiempo real para iOS" src=".github/assets/hero-dark-es.png" width="100%">
</picture>
<p>
<a href="README.md"><img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe</a> &nbsp;·&nbsp;
<a href="README.en.md"><img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English</a> &nbsp;·&nbsp;
<strong><img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español</strong>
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

**Sigue cada palabra en tu PDF al ritmo de la voz, en el lugar exacto.**

t'Lectio es una aplicación iOS de código abierto (`Swift` / `SwiftUI`) que resalta en tiempo real las palabras habladas sobre tu PDF durante clases, seminarios y sesiones de lectura.

## Capturas de pantalla

<table>
<tr>
<td align="center" width="25%"><img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Modo Enfoque en vivo" width="210"><br><sub><b>Modo Enfoque · En vivo</b></sub></td>
<td align="center" width="25%"><img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Mini tarjeta Picture-in-Picture" width="210"><br><sub><b>Mini tarjeta PiP</b></sub></td>
<td align="center" width="25%"><img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Ajustes de audio y accesibilidad" width="210"><br><sub><b>Audio y accesibilidad</b></sub></td>
<td align="center" width="25%"><img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="Lector PDF y telemetría" width="210"><br><sub><b>Lector PDF y telemetría</b></sub></td>
</tr>
</table>

## Requisitos de sistema y compilación

* **iOS mínimo:** `iOS 18.0+` (entorno CI actual: `Xcode 16.4`, `Swift 6.1`, `iOS 18.5 SDK`)

* **Apple SpeechAnalyzer (`iOS 26+`):** Protegido con `#if compiler(>=6.2)`. Solo se compila con **Xcode 26+ / Swift 6.2+**; queda excluido de las compilaciones IPA de CI con Xcode 16.4, que utilizan `SFSpeechRecognizer`.

* **Generación del proyecto:** `.xcodeproj` se genera desde `project.yml` mediante [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Motores de voz, protocolos y estado de verificación

| Motor | Protocolo / Transporte | Nivel de verificación | Notas técnicas | 
| ----- | ----- | ----- | ----- | 
| **Apple Speech** | `SFSpeechRecognizer` (En dispositivo / Apple) | Dispositivo físico + Simulador | El modo sin conexión depende del dispositivo, paquete de idioma y ajustes de iOS. | 
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (`iOS 26+`) | Contrato / Compilación condicional | Requiere `#if compiler(>=6.2)` (Xcode 26+). | 
| **Deepgram Nova-3 (EU)** | WebSocket en tiempo real | Pruebas unitarias + Contrato API | `wss://api.eu.deepgram.com`, Linear16 PCM a 16 kHz. | 
| **AssemblyAI / ElevenLabs / Speechmatics** | WebSocket en tiempo real | Pruebas unitarias + Contrato | El cierre de segmentos y resultados parciales varía según proveedor. | 
| **OpenAI Whisper / Groq Whisper** | HTTP por fragmentos (`REST / WAV`) | Pruebas unitarias + Contrato | Los fragmentos de audio se envían mediante peticiones HTTP periódicas. | 
| **Google Cloud STT / Azure AI Speech** | **HTTP por fragmentos (\~2,2 s · `REST / WAV`)** | Pruebas unitarias + Contrato | No es streaming WebSocket; funciona con fragmentos HTTP de \~2,2 s. | 

## Servicios de IA y privacidad

* **Significado contextual (`AIWordMeaningService.swift`):** Utiliza únicamente **Google Gemini API**.

* **Alerta contextual de turno (`CloudAIClient.swift`):** Admite **Groq**, **Cloudflare Workers AI** y **Google Gemini** (máximo 2 proveedores por solicitud).

* **Flujo de datos:** La extracción de texto PDF, Vision OCR y la alineación de palabras se ejecutan localmente en el dispositivo. Solo al activar STT en la nube o el asistente IA se envía el fragmento correspondiente al proveedor elegido; todas las claves API se guardan en el **Keychain** de iOS. Detalles: [PRIVACY.md](PRIVACY.md) · [SECURITY.md](SECURITY.md).

## Rendimiento y cobertura de pruebas

* **Motor de alineación (`WordMatcherEngine`):** El valor `0.011 ms` (P95: `0.016 ms`) mide exclusivamente el tiempo de CPU en memoria del motor de coincidencia; no representa la latencia total desde el micrófono hasta el resaltado en el PDF.

* **Control obligatorio de CI (`.github/workflows/build-ios.yml`):** Cada PR y lanzamiento ejecuta **108 pruebas unitarias (`PDFTakipTests`)** y **5 pruebas UI (`PDFTakipUITests`)** sin opción de omisión. Cada versión se publica con `tLectio.ipa`, `tLectio.ipa.sha256` y `build-manifest.json`.

* **Matriz de dispositivos físicos:** [DEVICE_TEST_MATRIX.md](https://www.google.com/search?q=DEVICE_TEST_MATRIX.md)

## Archivos del repositorio y guía de la Wiki

| Recurso | Contenido | 
| ----- | ----- | 
| [Inicio de la Wiki](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Home) | Índice central de documentación | 
| [Instalación rápida con Sideloadly](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Fthunderfwq-netizen%2Ft-Lectio%2Fwiki%2FES-Instalacion-Rapida-Sideloadly) | Instalación paso a paso del IPA sin firmar | 
| [Motores de voz y análisis de costes](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Motores-de-Voz-y-Analisis-de-Costes) | Los 9 motores, protocolos y cuotas | 
| [Rendimiento y métricas](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Fthunderfwq-netizen%2Ft-Lectio%2Fwiki%2FES-Rendimiento-y-Metricas) | Metodología de CPU, latencia, memoria y batería | 
| [Seguridad, privacidad y pruebas](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Seguridad-Privacidad-y-Pruebas) | Keychain, red y arquitectura de pruebas | 
| [Solución de problemas y FAQ](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Solucion-de-Problemas-y-FAQ) · [SUPPORT.es.md](SUPPORT.es.md) | Soluciones frecuentes y canales de soporte | 
| [CHANGELOG.md](CHANGELOG.md) · [CONTRIBUTING.md](CONTRIBUTING.md) | Historial de versiones y guía de contribución | 
