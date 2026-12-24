# t'Lectio

**Sigue cada palabra en tu PDF al ritmo de la voz, en el lugar exacto.**

t'Lectio es una aplicación iOS de código abierto (Swift / SwiftUI) que resalta en tiempo real las palabras habladas sobre tu PDF durante clases, seminarios y sesiones de lectura.

> **Idiomas:** [Türkçe](README.md) · [English](README.en.md) · Español (`README.es.md`)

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
