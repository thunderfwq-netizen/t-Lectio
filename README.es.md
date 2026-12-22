<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-dark-es.png">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-light-es.png">
  <img alt="t'Lectio — Asistente de seguimiento de PDF con voz en tiempo real" src=".github/assets/hero-dark-es.png" width="100%">
</picture>

<br/>
<br/>

**[<img src=".github/assets/flag-tr.svg" width="18" height="12" alt="TR"> Türkçe](https://github.com/thunderfwq-netizen/t-Lectio)** &nbsp;·&nbsp; **[<img src=".github/assets/flag-gb.svg" width="18" height="12" alt="EN"> English](README.en.md)** &nbsp;·&nbsp; **<img src=".github/assets/flag-es.svg" width="18" height="12" alt="ES"> Español**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20STT%20en%20la%20nube-0EA5E9?style=for-the-badge)](#comparacion)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Características](#caracteristicas)** &nbsp;·&nbsp;
**[¿Cómo funciona?](#arquitectura)** &nbsp;·&nbsp;
**[Motor y perfiles](#comparacion)** &nbsp;·&nbsp;
**[Instalación](#instalacion)** &nbsp;·&nbsp;
**[Pruebas](#pruebas)** &nbsp;·&nbsp;
**[Privacidad](#privacidad)**

</div>

---

> [!TIP]
> **Empieza sin conexión y sin necesidad de instalación:** `t'Lectio` funciona directamente sin necesidad de ninguna clave API gracias al reconocimiento de voz integrado en los dispositivos Apple y al diccionario incorporado de iOS. Cuando necesites precisión en la nube o una explicación de palabras mediante inteligencia artificial, puedes añadir de forma segura la clave del motor que elijas desde la propia aplicación con un solo toque.


> **Idioma de la Interfaz y Voz:** La interfaz de la app está actualmente en **turco**; el reconocimiento de voz en vivo y el seguimiento de PDF admiten **7 idiomas** (TR, EN, DE, FR, ES, IT, AR).

## 🎯 ¿Por qué t'Lectio?

Está diseñado para seguir al ponente en clases, en aulas con más de 900 personas, en seminarios o durante largas lecturas de PDF; para volver a encontrar la línea en la que te quedaste cuando apartas la vista del texto y para no perderte tu turno cuando te llegue:

- **Seguimiento visual de baja latencia:** capa de resaltado `CALayer` personalizada que funciona sobre `PDFKit` sin carga de anotaciones y con protección contra el desplazamiento manual de 3 segundos.
- **Resistente al discurso fuera del texto:** cuando el ponente sale del PDF para hacer una explicación, el seguimiento no se interrumpe, espera y se bloquea automáticamente al volver al texto.
- **Modo «Gran Auditorio» (más de 900 personas):** modo especial que se activa y desactiva con un solo botón; activa la detección de voz a distancia, la supresión de eco, la recuperación fonética ampliada y una potente alerta de activación de 4 pulsos; al desactivarlo, restaura tus ajustes personales.
- **Compatibilidad total incluso con PDF escaneados:** permite buscar al instante en documentos sin capa de texto gracias al motor **Vision OCR**, sensible a la temperatura y al estado de la batería.
- **Te acompaña incluso cuando estás en otra aplicación:** visualiza el flujo con la **«Tarjeta pequeña» (PiP)** flotando en segundo plano; cuando oigas tu nombre o la palabra de activación, vuelve al texto con un solo toque gracias a la vibración y la notificación.

---

<a id="caracteristicas"></a>
## ✨ Características destacadas

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Seguimiento de PDF en tiempo real</h3>
      Resalta al instante la palabra pronunciada en la página del PDF, desplaza la página de forma fluida hacia abajo y reduce la fatiga visual gracias al zoom de línea o zona.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 motores de voz y límite de consumo</h3>
      Alterna entre <b>Apple (integrado en el dispositivo)</b>, <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure y ElevenLabs</b>; pantalla de clave específica para cada motor seleccionado y seguimiento en tiempo real de la cuota y el consumo.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Modo «Gran Auditorio» (más de 900 personas)</h3>
      Modo especial independiente de otros ajustes: perfil de sonido a distancia para salas con techos altos y eco, búfer de activación de 10 segundos y retorno automático a los ajustes anteriores al desactivarlo.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Aviso inteligente de turno</h3>
      Cuando se detecta tu nombre o las palabras clave que hayas definido, tanto en el texto del PDF como en el habla fuera del PDF, se activa una vibración instantánea, una notificación y, opcionalmente, soporte contextual de Gemini.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Tolerancia personalizable</h3>
      Se adapta a cada hablante mediante las barras de «Confusión de letras», «Ayuda a la pronunciación fonética», «Protección contra omisión de palabras», <b>«Umbral de coincidencia»</b> y <b>«Retraso en conversaciones fuera del PDF»</b>.
    </td>
    <td width="50%" valign="top">
      <h3>✨ Significado de las palabras con IA</h3>
      Muestra en una ficha el significado, el uso y los sinónimos de la palabra seleccionada según el contexto de la frase; se guarda en el <b>«Cuaderno de palabras»</b> con un solo toque.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Modo de concentración y Estudio de temas</h3>
      Flujo de lectura centrado en la tipografía sin distracciones, con opciones de lectura <b>«Claro» / «Sepia» / «Oscuro»</b> con vista previa visual, y temas de biblioteca, además de una guía de uso integrada.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence y Copia de seguridad</h3>
      Velocidad de lectura (WPM), índice de confianza de la sesión, palabras omitidas, historial de lectura permanente y copia de seguridad/restauración en un único archivo <b>JSON</b> para todos los datos.
    </td>
  </tr>
</table>

---

<a id="arquitectura"></a>
## 🧭 Arquitectura del sistema

```mermaid
flowchart LR
    A["🎙️ Micrófono / Sonido de aula y auditorio"] --> B["ClassroomAudioProcessor<br/>Ganancia y supresión de ruido"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>Integrado en el dispositivo"]
    C --> D2["Deepgram y 6 STT en la nube<br/>Transmisión en directo + seguimiento de cuotas"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Desplazamiento automático y zoom"]
    E --> G["🔔 Aviso de turno<br/>Vibración + notificación"]
    E --> H["🪟 Tarjeta pequeña y modo de concentración"]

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

<a id="comparacion"></a>
## ⚙️ Motores de voz y perfiles de tolerancia

| Motor de voz | Modo de funcionamiento | Cuota gratuita / Crédito | Ventaja destacada |
| :--- | :--- | :--- | :--- |
| **Apple Nueva generación / Clásico** | Integrado en el dispositivo (sin conexión) | Gratuito ilimitado | Sin configuración de API, máxima privacidad |
| **Deepgram Nova-3 (Pro)** | WebSocket en tiempo real | 200 $ de crédito único (~690 horas) | Latencia muy baja, compatibilidad con palabras clave (keyterm) |
| **Speechmatics (Linden/Melia)** | WebSocket en tiempo real (UE) | Crédito único de 100 $ (~330–500 horas) | Gran precisión con acentos y en entornos ruidosos |
| **AssemblyAI (3.7 Realtime)** | WebSocket en tiempo real | Crédito único de 50 $ (~166 horas) | Configuración rápida sin necesidad de tarjeta de crédito |
| **Google Cloud STT** | Transmisión de audio en directo | 60 min mensuales + 300 $ para cuentas nuevas (~312 horas) | Amplia variedad de idiomas e integración con Google Cloud |
| **Gladia (servidor en la UE)** | WebSocket V2 en directo (UE) | 50 € de crédito gratuito (~73–130 horas) | Servidor en Europa y soporte fluido en varios idiomas |
| **Azure AI Speech** | Transmisión de audio en directo (selección de región) | 5 horas gratis al mes (plan F0) | Cuota gratuita que se renueva cada mes |
| **ElevenLabs Scribe** | WebSocket en tiempo real | 10 000 créditos al mes (~25–30 min/mes) | Consulta de créditos en tiempo real con un solo toque desde la aplicación |

<details>
<summary><b>🎚️ Ver perfiles de pronunciación y tolerancia</b></summary>
<br/>

| Perfil | Umbral de coincidencia | Omisión de palabras | ¿Para quién? |
| :--- | :---: | :---: | :--- |
| **Estándar** | Equilibrado (~80 %) | Protección de una sola palabra | Entornos de lectura claros y fluidos |
| **Adaptable** | Personalizado (65 % – 92 %) | 1 – 4 palabras (ajustable) | Para quienes desean configurar sus propios umbrales y retrasos |
| **Máximo apoyo** | Flexible | Hasta 4 palabras | Pronunciación difícil, sonido lejano o hablantes rápidos |

</details>

---

## 🧰 Pila tecnológica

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

## 📂 Estructura del proyecto

<details>
<summary><b>📁 Abrir todo el árbol de directorios y módulos</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # XcodeGen + xcodebuild: integración continua (CI) y generación de archivos .ipa sin firmar
│   └── codeql.yml                   # Análisis automático de seguridad estática
├── project.yml                      # Configuración de objetivos y compilación de XcodeGen
├── PDFTakip/
│   ├── App/                         # Punto de entrada de la aplicación (PDFTakipApp)
│   ├── Audio/                       # Procesamiento de voz de clase, STT de Apple, Deepgram y 6 servicios de STT en la nube, PiP
│   ├── Core/                        # Emparejador, normalización, OCR, extractor de PDF, IA, Keychain, seguimiento de cuotas
│   ├── Models/                      # AppSettings, WordToken, modelos de biblioteca y de sesión
│   ├── ViewModels/                  # ReaderViewModel y sus extensiones modulares
│   ├── Views/                       # Lector, Modo de Enfoque, Biblioteca, Libro de palabras, Ajustes
│   └── Resources/                   # Info.plist y PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # Paquete completo de 15 pruebas unitarias y de resistencia
└── PDFTakipUITests/                 # Pruebas de automatización de la interfaz
```

</details>

---

<a id="instalacion"></a>
## 🚀 Instalación y compilación

### Requisitos previos

- **macOS** y **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Inicio rápido

```bash
# 1. Clona el repositorio
git clone https://github.com/thunderfwq-netizen/t-Lectio.git
cd t-Lectio

# 2. Crea el proyecto de Xcode
xcodegen generate

# 3. Ábrelo con Xcode y ejecútalo
open PDFTakip.xcodeproj
```

### Claves de nube opcionales y límite de gasto

Desde la aplicación, ve a la renovada pantalla **Ajustes → Servicios y API**:

- Consulta tu **Estado de Conexión** de un vistazo en tres tarjetas compactas: **Motor de Voz**, **IA de Palabras (Gemini)** e **IA de Turno**.
- Configura el motor de voz en la nube seleccionado en su tarjeta desplegable protegida con **iOS Keychain** mediante **Pegar** en un toque, y controla el gasto estimado en `$`, los minutos gratuitos restantes y el saldo en vivo de ElevenLabs desde **Uso y Cuota**.
- Administra las claves de **Google Gemini**, **Groq (~180 ms)** y **Cloudflare Workers AI** en tarjetas desplegables uniformes, junto con la **Cadena de Respaldo Activa** (`Groq → Cloudflare → Gemini`) para avisos de turno y explicaciones contextuales de palabras.

> [!IMPORTANT]
> Las claves API nunca se escriben en el código fuente ni en el archivo `Info.plist`; solo se almacenan en el **llavero cifrado de iOS (Keychain)** del dispositivo.

### CI/CD (GitHub Actions)

El flujo de trabajo `.github/workflows/build-ios.yml` compila el proyecto con `XcodeGen` en cada paso de `push` y `pull_request`, verifica los paquetes de prueba y genera automáticamente el paquete `.ipa` sin firmar listo para su distribución.

---

<a id="pruebas"></a>
## 🧪 Pruebas y garantía de calidad

<details>
<summary><b>✅ 15 paquetes de pruebas unitarias + pruebas de interfaz de usuario</b></summary>
<br/>

| Categoría | Paquetes de pruebas |
| :--- | :--- |
| **Emparejamiento y lenguaje** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Seguimiento en tiempo real** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Sonido, red y resistencia** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests`, `PartialGuardAndCloudSTTTests` |
| **Aplicación y persistencia** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests`, `PDFExtractorTests` |
| **Automatización de la interfaz** | `PDFTakipUITests` |

</details>

### Verificación en Dispositivo Físico (iPhone 15 · iOS 27.0 — 22 dic. 2026)

Verificado en hardware real **iPhone 15 (`iPhone15,4`)** — **18/19 APROBADO, 1 PARCIAL** (matriz completa: [`DEVICE_TEST_MATRIX.md`](DEVICE_TEST_MATRIX.md)):

| Escenario | Métricas de Hardware Verificadas | Estado |
| :--- | :--- | :---: |
| **Benchmark Integrado (4 pruebas)** | 500/500 emparejamiento prom. `0.011 ms` (P95 `0.016 ms`), `22/22` corruptas/acentuadas, PDFKit 10 pág. `60.8 ms` (`+1.2 MB`), `60 FPS`, UI `0.00 ms` | **APROBADO** |
| **25 Min en Segundo Plano + PiP (Juego Activo)** | Sesión Deepgram 316 pág. / 99.471 palabras; 0 fallos, `136.4 → 143.8 MB` (`+7.4 MB`, pico `236 MB`), `60 FPS`, térmico `Normal` | **APROBADO** |
| **Modo Avión → Respaldo → Recuperación Auto** | Cambio fluido a Apple local y retorno automático a Deepgram (`129.5 → 121.5 MB`, delta `0 MB`, `60 FPS`) | **APROBADO** |
| **Siri / Llamada / Bluetooth y Alerta de Turno** | Recuperación automática tras Siri y llamadas, cambio en vivo a auriculares Bluetooth, alerta de turno PiP + notificación local | **APROBADO** |
| **Estrés 400 Pág., OCR y Copia JSON** | PDF 50+ MB doble columna (pico `177 → 109.9 MB`), OCR 301+199 pág. (pico `227.7 → 123 MB`), respaldo JSON + tarjeta Gemini | **APROBADO** |
| **Multi-Nube STT y `X-Goog-Api-Key`** | Deepgram UE en vivo + respaldo local automático ante 403 de Google Cloud verificados; flujo de pago de Google Cloud requiere tarjeta | **PARCIAL** |

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

CI ejecuta la suite unitaria `PDFTakipTests` en cada push (`PDFTakipUITests` está disponible para ejecución local u opcional en simulador). El estilo del código se mantiene mediante las reglas de `.swiftformat` y `.swiftlint.yml`; las comprobaciones de seguridad se ejecutan automáticamente a través de `codeql.yml`.

---

<a id="privacidad"></a>
## 🔒 Privacidad y seguridad

- **Cero información confidencial incrustada:** las claves se almacenan únicamente en el `Keychain` interno del dispositivo.
- **Arquitectura con prioridad offline:** el reconocimiento interno de Apple y el diccionario del sistema no requieren conexión a Internet.
- **Flujo de datos transparente:** la explicación de la palabra generada por la inteligencia artificial solo envía la palabra en cuestión y el contexto de la frase cuando el usuario la activa; la declaración `PrivacyInfo.xcprivacy` es completa.

---

<div align="center">

**t'Lectio** — *Escucha, sigue y evita que te pierdas tu turno.*

</div>
