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
[![License: MIT](https://img.shields.io/badge/License-MIT-F59E0B?style=for-the-badge)](LICENSE)

<br/>

**[Características](#caracteristicas)** &nbsp;·&nbsp;
**[¿Cómo funciona?](#arquitectura)** &nbsp;·&nbsp;
**[Motor y perfiles](#comparacion)** &nbsp;·&nbsp;
**[Instalación](#instalacion)** &nbsp;·&nbsp;
**[Capturas](#capturas)** &nbsp;·&nbsp;
**[Pruebas](#pruebas)** &nbsp;·&nbsp;
**[Privacidad](#privacidad)** &nbsp;·&nbsp;
**[Soporte](SUPPORT.md)**

</div>

---

> [!TIP]
> **Empieza sin conexión y sin configuración ni clave API:** `t'Lectio` funciona directamente sin necesidad de ninguna clave API gracias al reconocimiento de voz integrado en los dispositivos Apple y al diccionario incorporado de iOS. Cuando necesites precisión en la nube o una explicación de palabras mediante inteligencia artificial, puedes añadir de forma segura la clave del motor que elijas desde la propia aplicación con un solo toque.


> **Idioma de la Interfaz y Voz:** La interfaz de la app está actualmente en **turco**; el reconocimiento de voz en vivo y el seguimiento de PDF admiten **7 idiomas** (TR, EN, DE, FR, ES, IT, AR).

## 🎯 ¿Por qué t'Lectio?

Está diseñado para seguir al ponente en clases, en aulas con más de 900 personas, en seminarios o durante largas lecturas de PDF; para volver a encontrar la línea en la que te quedaste cuando apartas la vista del texto y para no perderte tu turno cuando te llegue:

- **Seguimiento visual de baja latencia:** capa de resaltado `CALayer` personalizada que funciona sobre `PDFKit` sin carga de anotaciones y con protección contra el desplazamiento manual de 3 segundos.
- **Resistente al discurso fuera del texto:** cuando el ponente sale del PDF para hacer una explicación, el seguimiento no se interrumpe, espera y se bloquea automáticamente al volver al texto.
- **Modo «Gran Auditorio» (Perfil de software para voz lejana):** perfil de un toque que activa ganancia a distancia, supresión de eco, recuperación fonética ampliada y alerta de 4 pulsos, restaurando tus ajustes anteriores al desactivarlo (verificación de perfil de software; consulta `DEVICE_TEST_MATRIX.md` para el alcance).
- **Compatibilidad total incluso con PDF escaneados:** extrae en el dispositivo un mapa temporal de palabras y coordenadas mediante Vision OCR para el resaltado en vivo, sin modificar el PDF original ni escribir una capa de texto permanente.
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
      <h3>🏛️ Modo «Gran Auditorio» (Perfil de voz lejana)</h3>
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

<a id="capturas"></a>
## 📱 Capturas reales de la aplicación (iPhone 15 · iOS 27.0)

> La imagen superior es una portada ilustrativa; las 5 imágenes siguientes son **capturas reales de la aplicación** obtenidas durante la verificación en hardware físico del 22 de diciembre de 2026 en **iPhone 15 (`iPhone15,4`) · iOS 27.0** (nombres de documentos personales anonimizados).

<table>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/focus-mode-live.jpg" alt="Modo de Enfoque y Resaltado en Vivo" width="220"><br/>
      <b>Modo de Enfoque y Resaltado</b><br/><sub>Seguimiento de palabras en tiempo real sobre el PDF</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/pip-mini-card.jpg" alt="Tarjeta PiP en Segundo Plano" width="220"><br/>
      <b>Tarjeta PiP en Segundo Plano</b><br/><sub>Seguimiento en vivo y aviso de turno desde otra app</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/telemetry-hud-reader.jpg" alt="Lector y HUD de Telemetría" width="220"><br/>
      <b>Lector y HUD de Telemetría</b><br/><sub>Monitor en vivo de RAM, FPS y emparejamiento</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/settings-audio-accessibility.jpg" alt="Ajustes de Voz y Accesibilidad" width="220"><br/>
      <b>Ajustes de Voz y Accesibilidad</b><br/><sub>9 motores de voz y perfil de Gran Auditorio</sub>
    </td>
    <td align="center" width="33%">
      <img src=".github/assets/screenshots/device-benchmark-iphone15.jpg" alt="Benchmark Integrado de 4 Pruebas" width="220"><br/>
      <b>Benchmark Integrado (4 Pruebas)</b><br/><sub>Emparejamiento de 500 palabras en memoria y estrés PDFKit</sub>
    </td>
    <td align="center" width="33%">
      <b>Registros de Verificación</b><br/><sub><a href="DEVICE_TEST_MATRIX.md">DEVICE_TEST_MATRIX.md</a> · <a href="PRIVACY.md">PRIVACY.md</a></sub>
    </td>
  </tr>
</table>

---

<a id="comparacion"></a>
## ⚙️ Motores de voz y perfiles de tolerancia

| Motor de voz | Modo de operación | Clave API | Ventaja principal |
| :--- | :--- | :---: | :--- |
| **Apple Nueva generación (`SpeechAnalyzer`, iOS 26+)** | En el dispositivo (descarga el modelo de idioma de Apple la primera vez si falta; sin conexión tras instalarlo) | No requiere | Cero configuración API, prioridad sin conexión |
| **Apple Clásico (`SFSpeechRecognizer`)** | En el dispositivo si hay soporte local; de lo contrario puede usar Apple Cloud (rotación de 45 s) | No requiere | Amplia compatibilidad con iOS 18+ |
| **Deepgram Nova-3** | WebSocket en tiempo real | Requerida | Baja latencia y soporte de palabras clave (`keyterm`) |
| **Speechmatics** | WebSocket en tiempo real (UE) | Requerida | Alta precisión con acentos y ruido ambiental |
| **AssemblyAI (3.7 Realtime)** | WebSocket en tiempo real | Requerida | Integración rápida en streaming |
| **Google Cloud STT** | Transmisión en vivo (`X-Goog-Api-Key`) | Requerida | Amplia cobertura de idiomas e integración Cloud |
| **Gladia (Servidor UE)** | WebSocket V2 en vivo (UE) | Requerida | Servidor europeo y transmisión multilingüe |
| **Azure AI Speech** | Transmisión en vivo (región seleccionable) | Requerida | Selección de región y soporte empresarial |
| **ElevenLabs Scribe** | WebSocket en tiempo real | Requerida | Consulta de créditos en vivo desde la app |

> **Nota sobre precios y cuotas (Última verificación: 23 dic. 2026):** Dado que los créditos gratuitos y tarifas cambian con el tiempo, el análisis detallado de costes se mantiene en [GitHub Wiki — Motores de Voz y Análisis de Costes](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Motores-de-Voz-y-Analisis-de-Costes) (Wiki: 30 páginas — 10 TR / 10 EN / 10 ES).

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
t-Lectio/
├── .github/
│   ├── workflows/
│   │   ├── build-ios.yml            # XcodeGen 2.42.0 + xcodebuild CI, PDFTakipTests y generación de .ipa sin firmar
│   │   ├── codeql.yml               # Análisis estático semanal (domingos 03:00 UTC) + ejecución manual
│   │   └── docs-check.yml           # Validación de Markdown, enlaces, anclas y paridad de README en 3 idiomas
│   ├── ISSUE_TEMPLATE/              # Plantillas de reporte de errores y solicitud de funciones
│   └── PULL_REQUEST_TEMPLATE.md     # Lista de verificación para Pull Requests
├── project.yml                      # Configuración de objetivos y compilación de XcodeGen
├── CHANGELOG.md                     # Historial de versiones (preliminares 1.0.0, 1.0.1)
├── CODE_OF_CONDUCT.md               # Código de conducta de la comunidad (Contributor Covenant 2.1)
├── CONTRIBUTING.md                  # Guía de contribución y desarrollo
├── DEVICE_TEST_MATRIX.md            # Matriz de pruebas en dispositivo físico (iPhone 15 · iOS 27.0)
├── LICENSE                          # Licencia MIT
├── PRIVACY.md                       # Política de privacidad, Keychain y flujo de datos
├── SECURITY.md                      # Política de seguridad (versión preliminar 1.0.x)
├── SUPPORT.md                       # Centro de soporte y ayuda
├── PDFTakip/
│   ├── App/                         # Punto de entrada de la aplicación (PDFTakipApp)
│   ├── Audio/                       # Procesamiento de voz de clase, STT de Apple, Deepgram y 6 servicios de STT en la nube, PiP
│   ├── Core/                        # Emparejador, normalización, OCR, extractor de PDF, IA, Keychain, seguimiento de cuotas
│   ├── Models/                      # AppSettings, WordToken, modelos de biblioteca y de sesión
│   ├── ViewModels/                  # ReaderViewModel y sus extensiones modulares
│   ├── Views/                       # Lector, Modo de Enfoque, Biblioteca, Libro de palabras, Ajustes
│   └── Resources/                   # Info.plist y PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 15 suites de pruebas unitarias (108 métodos func test*)
└── PDFTakipUITests/                 # 1 suite de automatización de interfaz (5 métodos func test*)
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

`.github/workflows/build-ios.yml` se ejecuta en `push` de código (`main`/`master`), `pull_request` y etiquetas `v*` (excluyendo `**.md`, `LICENSE` y `.gitignore` mediante `paths-ignore`), genera el proyecto con `XcodeGen 2.42.0`, ejecuta `PDFTakipTests` y empaqueta `tLectio.ipa` sin firmar + `.sha256`. `.github/workflows/docs-check.yml` valida Markdown, enlaces, anclas y paridad de README en cambios de documentación/recursos, mientras que `.github/workflows/codeql.yml` se ejecuta semanalmente (domingos 03:00 UTC) y de forma manual.

---

<a id="pruebas"></a>
## 🧪 Pruebas y garantía de calidad

<details>
<summary><b>✅ 15 Suites de Pruebas Unitarias (108 Métodos) + Pruebas UI (5 Métodos)</b></summary>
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

CI ejecuta las pruebas unitarias `PDFTakipTests` (15 archivos / 108 métodos) y las puertas de calidad obligatorias (`try!`/`as!`, comprobación regex básica de secretos, `plutil -lint`) en cambios de código (`PDFTakipUITests` se ejecuta localmente en simulador). `.swiftformat` y `.swiftlint.yml` están incluidos para comprobaciones locales del desarrollador (actualmente no se ejecutan automáticamente en CI); el análisis de seguridad estática se ejecuta con `codeql.yml` semanalmente (domingos 03:00 UTC) y bajo demanda.

---

<a id="privacidad"></a>
## 🔒 Privacidad y seguridad

- **Cero secretos incrustados:** Todas las claves API se guardan únicamente en **iOS Keychain** cifrado (`ThisDeviceOnly`) y se excluyen de las copias JSON.
- **Arquitectura sin conexión por defecto:** Los archivos PDF, Vision OCR y el diccionario integrado de iOS se ejecutan en el dispositivo. Apple Nueva generación (`SpeechAnalyzer`) descarga el modelo de idioma solo si aún no está instalado y funciona sin conexión después; Apple Clásico (`SFSpeechRecognizer`) puede recurrir a Apple Cloud si no hay soporte local.
- **Flujo de datos transparente (STT en la nube e IA):** Si activas un motor de voz en la nube (Deepgram, Speechmatics, AssemblyAI, Google Cloud STT, Gladia, Azure AI Speech o ElevenLabs), el audio del micrófono en vivo se transmite directamente al proveedor seleccionado con tu propia clave API. Las explicaciones de palabras con IA envían únicamente la palabra seleccionada y su contexto de oración cuando lo solicitas. Se incluye `PrivacyInfo.xcprivacy`. Consulta [`PRIVACY.md`](PRIVACY.md) para la política completa de privacidad y flujo de datos.

---

<div align="center">

**t'Lectio** — *Escucha, sigue y evita que te pierdas tu turno.* · [Licencia MIT](LICENSE) · [Privacidad](PRIVACY.md) · [Soporte](SUPPORT.md) · [GitHub Wiki (30 páginas)](https://github.com/thunderfwq-netizen/t-Lectio/wiki/ES-Home)

</div>
