<div align="center">
  <img alt="t'Lectio — Seguimiento de PDF por voz en tiempo real para iOS" src=".github/assets/hero-dark.png" width="100%">

  <p>[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](README.md) &nbsp;·&nbsp; [<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](README.en.md) &nbsp;·&nbsp; **<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español**</p>

  <p>
[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-6.1%20%C2%B7%20Xcode%2016.4-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20Vision%20OCR-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![CI](https://img.shields.io/badge/CI-Unit%20%2B%20UI%20Tests-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)
  </p>
</div>

# t'Lectio

**Sigue cada palabra en tu PDF al ritmo de la voz, en el lugar exacto.**

t'Lectio es una aplicación iOS de código abierto (Swift / SwiftUI) que resalta en tiempo real las palabras habladas sobre tu PDF durante clases, seminarios y sesiones de lectura.



## Capturas de pantalla

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/01_Canli_PDF_Takibi.webp" alt="Seguimiento PDF en vivo" width="200"><br><sub><b>Seguimiento PDF en vivo</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/02_Odak_Modu_OLED.webp" alt="Modo Enfoque (OLED)" width="200"><br><sub><b>Modo Enfoque (OLED)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/03_Odak_Modu_Sepya.webp" alt="Modo Enfoque (Sepia)" width="200"><br><sub><b>Modo Enfoque (Sepia)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/04_Yapay_Zeka_Sozluk.webp" alt="Diccionario IA contextual" width="200"><br><sub><b>Diccionario IA contextual</b></sub></td>
  </tr>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/05_PiP_3_Tema.webp" alt="Mini tarjeta PiP (3 temas)" width="200"><br><sub><b>Mini tarjeta PiP (3 temas)</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/06_Akilli_Kutuphane.webp" alt="Biblioteca inteligente" width="200"><br><sub><b>Biblioteca inteligente</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/07_Kelime_Atlama.webp" alt="Salto instantáneo de palabra" width="200"><br><sub><b>Salto instantáneo de palabra</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/08_Buyuk_Amfi_Ayarlar.webp" alt="Auditorio y ajustes" width="200"><br><sub><b>Auditorio y ajustes</b></sub></td>
  </tr>
</table>

## Requisitos de sistema y compilación
- **iOS mínimo:** `iOS 18.0+` (entorno CI actual: `Xcode 16.4`, `Swift 6.1`, `iOS 18.5 SDK`)
- **Apple SpeechAnalyzer (`iOS 26+`):** Protegido con `#if compiler(>=6.2)`. Solo se compila con **Xcode 26+ / Swift 6.2+**; no se incluye en las compilaciones IPA actuales de CI con Xcode 16.4 (que utilizan Apple Speech).

## Motores de voz, protocolos y estado de verificación
| Motor | Protocolo / Transporte | Nivel de verificación | Notas técnicas |
| :--- | :--- | :--- | :--- |
| **Apple Speech** | `SFSpeechRecognizer` (Local / Apple) | Dispositivo físico (En vivo) | Puede funcionar sin conexión según el modelo de iPhone y los paquetes de idioma descargados. |
| **Apple SpeechAnalyzer** | `SpeechAnalyzer` (iOS 26+) | Solo Xcode 26+ / Swift 6.2+ | No se compila en las entregas IPA de CI con Xcode 16.4. |
| **Deepgram Nova-3** | WebSocket (WSS · Streaming) | Dispositivo físico (En vivo) | Requiere tu propia clave API. |
| **ElevenLabs Scribe** | WebSocket (WSS · Streaming) | Contrato / API + Parcial | El cierre de segmentos (`commit: false`) y la reconexión se validan por separado. |
| **AssemblyAI / Speechmatics / Gladia** | WebSocket (WSS · Streaming) | Contrato / Metadatos API | Las pruebas prolongadas en vivo por proveedor se documentan aparte. |
| **Google Cloud STT** | **HTTP por fragmentos (~2,2 s · REST)** | Parcial (requiere facturación; respaldo 403 verificado) | No es streaming WebSocket continuo; envía fragmentos de ~2,2 s por HTTP. |
| **Azure AI Speech** | **HTTP por fragmentos (~2,2 s · WAV)** | Contrato / Metadatos API | No es streaming WebSocket continuo; envía fragmentos WAV de ~2,2 s por HTTP. |

## Servicios de IA y privacidad
t'Lectio **no utiliza servidores intermediarios**. Todas las solicitudes salen directamente desde tu iPhone al proveedor que elijas, y tus claves API se guardan exclusivamente en **iOS Keychain** (nunca en copias JSON):
1. **Definición de palabras con IA (`AIWordMeaningService.swift`):** Usa **únicamente Google Gemini API** y envía solo la palabra seleccionada junto a un breve contexto. Sin clave, el diccionario integrado de iOS funciona sin conexión.
2. **Alerta contextual de turno (`CloudAIClient.swift`):** Gestiona **Groq, Cloudflare Workers AI y Gemini**, probando **como máximo 2 proveedores por solicitud**.

## Alcance de rendimiento y control en CI
- **`0.011 ms` (P95: `0.016 ms`):** Corresponde únicamente al tiempo de CPU en memoria de `WordMatcherEngine`—**no a la latencia total desde el micrófono hasta el resaltado**.
- **Control obligatorio en CI:** Cada Pull Request y lanzamiento ejecuta `PDFTakipTests` y `PDFTakipUITests`; no es posible publicar sin aprobar ambas suites. Cada IPA incluye `tLectio.ipa.sha256` y `build-manifest.json`.

## Soporte y Wiki técnica
- Guía de solución de problemas: [`SUPPORT.es.md`](SUPPORT.es.md)
- Wiki técnica (ES): `wiki/es/Home.md`, `wiki/es/Speech-Engines-and-Protocols.md`, `wiki/es/AI-Services-and-Privacy.md`, `wiki/es/Performance-and-Verification.md`