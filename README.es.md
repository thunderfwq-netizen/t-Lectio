<div align="center">

<img alt="t'Lectio — Asistente de Seguimiento de PDF por Voz en Tiempo Real" src=".github/assets/hero-dark.png" width="100%">

<br/>
<br/>

**[🇹🇷 Türkçe](README.md)** &nbsp;·&nbsp; **[🇬🇧 English](README.en.md)** &nbsp;·&nbsp; **🇪🇸 Español**

<br/>

[![iOS](https://img.shields.io/badge/iOS-18.0%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-PDFKit%20%2B%20CALayer-1C1C1E?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Speech](https://img.shields.io/badge/STT-Apple%20%2B%207%20Motores%20Nube-0EA5E9?style=for-the-badge)](#comparacion)
[![AI](https://img.shields.io/badge/AI-Gemini%20%2B%20Vision%20OCR-6366F1?style=for-the-badge)](https://ai.google.dev)
[![CI](https://img.shields.io/badge/CI-XcodeGen%20%2B%20Actions-10B981?style=for-the-badge&logo=githubactions&logoColor=white)](.github/workflows/build-ios.yml)

<br/>

**[Funciones](#funciones)** &nbsp;·&nbsp;
**[Arquitectura](#arquitectura)** &nbsp;·&nbsp;
**[Motores y Perfiles](#comparacion)** &nbsp;·&nbsp;
**[Instalación](#instalacion)** &nbsp;·&nbsp;
**[Pruebas](#pruebas)** &nbsp;·&nbsp;
**[Privacidad](#privacidad)**

</div>

---

> [!TIP]
> **Empieza sin conexión y sin configuración:** `t'Lectio` funciona desde el primer momento gracias al reconocimiento de voz en el dispositivo de Apple y al diccionario integrado de iOS, sin necesidad de claves API. Cuando quieras precisión en la nube o explicaciones de vocabulario con IA, puedes añadir las claves de tu motor elegido de forma segura dentro de la app.

## 🎯 ¿Por qué t'Lectio?

Diseñado para clases, auditorios de más de 900 personas, seminarios y lecturas extensas de PDF para seguir al orador en vivo, recuperar tu línea al instante si apartas la vista y nunca perder tu turno:

- **Seguimiento visual en milisegundos:** Capa personalizada `CALayer` sobre `PDFKit` sin sobrecarga de anotaciones y con protección de 3 segundos al desplazarte manualmente.
- **Resistente a comentarios fuera del texto:** Si el orador se sale del PDF para explicar algo, el seguimiento espera sin desincronizarse y se vuelve a fijar automáticamente al regresar al texto.
- **Modo Gran Auditorio (900+ Personas):** Un modo especial independiente que se activa con un interruptor: optimiza la captura lejana, la supresión de eco, el búfer de disparo de 10 segundos y las alertas de 4 pulsos, restaurando tus ajustes anteriores al desactivarlo.
- **Soporte completo para PDF escaneados:** Convierte documentos sin capa de texto en texto buscable mediante un motor **Vision OCR** consciente de la temperatura y la batería.
- **Contigo incluso en otras apps:** Sigue la lectura con la **Tarjeta Flotante (PiP)** en segundo plano y vuelve al texto con un toque cuando se detecte tu nombre o palabra clave.

---

<a id="funciones"></a>
## ✨ Funciones Principales

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎯 Seguimiento de PDF en Tiempo Real</h3>
      Resalta al instante cada palabra hablada sobre el PDF, desplaza la página con suavidad y ofrece zoom por línea o región para reducir la fatiga visual.
    </td>
    <td width="50%" valign="top">
      <h3>🎙️ 9 Motores de Voz y Límite de Gasto</h3>
      Alterna entre <b>Apple (En el dispositivo)</b> y <b>Deepgram, Speechmatics, AssemblyAI, Google Cloud, Gladia, Azure y ElevenLabs</b>, con pantalla de clave exclusiva para el motor activo y control de cuota en vivo.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🏛️ Modo Gran Auditorio (900+ Personas)</h3>
      Modo especial independiente para aulas con eco: ganancia ultralejana, rescate fonético, palabras señal ampliadas y retorno automático a tus ajustes previos.
    </td>
    <td width="50%" valign="top">
      <h3>🔔 Alerta Inteligente de Turno</h3>
      Detecta tu nombre o palabras clave tanto en el PDF como en comentarios fuera del texto, enviando vibración, notificación y soporte contextual opcional con Gemini.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎚️ Tolerancia Personalizable</h3>
      Ajusta la confusión de letras, el soporte fonético, la tolerancia a omisiones, el <b>Umbral de Coincidencia</b> y la <b>Espera Fuera del Texto</b> con controles nativos simples.
    </td>
    <td width="50%" valign="top">
      <h3>✨ Significado de Palabras con IA</h3>
      Toca cualquier palabra para ver su definición según el contexto de la frase, ejemplos y sinónimos, y guárdala con un toque en tu <b>Cuaderno de Vocabulario</b>.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📖 Modo Enfoque y Estudio de Temas</h3>
      Flujo de lectura tipográfico sin distracciones, temas <b>Claro / Sepia / Oscuro</b> con vista previa para lector y biblioteca, y <b>Guía de Ajustes</b> integrada.
    </td>
    <td width="50%" valign="top">
      <h3>📊 t'Lectio Intelligence y Respaldo</h3>
      Métricas de velocidad (WPM), confianza de coincidencia, palabras omitidas, historial persistente y <b>copia de seguridad / restauración JSON</b> en un solo archivo.
    </td>
  </tr>
</table>

---

<a id="arquitectura"></a>
## 🧭 Arquitectura del Sistema

```mermaid
flowchart LR
    A["🎙️ Micrófono / Audio de Aula y Auditorio"] --> B["ClassroomAudioProcessor<br/>Ganancia y Supresión de Ruido"]
    B --> C["SpeechPipelineCoordinator"]
    C --> D1["Apple Speech / Analyzer<br/>En el Dispositivo"]
    C --> D2["Deepgram y 6 STT en la Nube<br/>Flujo en Vivo + Control de Cuota"]
    D1 --> E["TextNormalizer &<br/>WordMatcherEngine"]
    D2 --> E
    E --> F["📄 PDFKit CALayer Overlay<br/>Auto-Desplazamiento y Zoom"]
    E --> G["🔔 Alerta de Turno<br/>Vibración + Notificación"]
    E --> H["🪟 Tarjeta Flotante (PiP) y Modo Enfoque"]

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
## ⚙️ Motores de Voz y Perfiles de Tolerancia

| Motor de Voz | Modo | Cuota / Crédito Gratuito | Ventaja Principal |
| :--- | :--- | :--- | :--- |
| **Apple SpeechAnalyzer / Clásico** | En el dispositivo (Sin conexión) | Gratuito ilimitado | Sin configuración API, máxima privacidad |
| **Deepgram Nova-3 (Pro)** | WebSocket en tiempo real | $200 de crédito único (~690 h) | Latencia ultrabaja y refuerzo de términos clave |
| **Speechmatics (Linden/Melia)** | WebSocket en tiempo real (UE) | $100 de crédito único (~330–500 h) | Alta precisión con acentos y ruido ambiental |
| **AssemblyAI (3.7 Realtime)** | WebSocket en tiempo real | $50 de crédito único (~166 h) | Registro rápido sin tarjeta de crédito |
| **Google Cloud STT** | Transmisión en vivo | 60 min/mes + $300 cuenta nueva (~312 h) | Amplia cobertura de idiomas e integración GCP |
| **Gladia (Servidor UE)** | WebSocket V2 en vivo (UE) | €50 de crédito gratuito (~73–130 h) | Servidores europeos y sólido soporte multilingüe |
| **Azure AI Speech** | Transmisión en vivo (Región) | 5 horas/mes gratis (plan F0) | Se renueva automáticamente cada mes |
| **ElevenLabs Scribe** | WebSocket en tiempo real | 10.000 créditos/mes (~25–30 min/mes) | Consulta de crédito en vivo con un toque desde la app |

<details>
<summary><b>🎚️ Ver Perfiles de Tolerancia de Pronunciación</b></summary>
<br/>

| Perfil | Umbral de Coincidencia | Protección de Omisión | Ideal Para |
| :--- | :---: | :---: | :--- |
| **Estándar** | Equilibrado (~80%) | 1 palabra | Entornos claros y lectura fluida |
| **Adaptativo** | Personalizable (65% – 92%) | 1 – 4 palabras (ajustable) | Usuarios que desean ajustar umbrales y tiempos |
| **Soporte Máximo** | Flexible | Hasta 4 palabras | Pronunciación exigente, voz lejana o ritmo rápido |

</details>

---

## 🧰 Stack Tecnológico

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

## 📂 Estructura del Proyecto

<details>
<summary><b>📁 Desplegar árbol completo de directorios y módulos</b></summary>

```text
PDFTakip/
├── .github/workflows/
│   ├── build-ios.yml                # CI con XcodeGen + xcodebuild y generación de .ipa sin firmar
│   └── codeql.yml                   # Análisis estático de seguridad automático
├── project.yml                      # Configuración de targets y compilación de XcodeGen
├── PDFTakip/
│   ├── App/                         # Punto de entrada de la app (PDFTakipApp)
│   ├── Audio/                       # DSP de aula, Apple STT, Deepgram y 6 STT nube, PiP
│   ├── Core/                        # Emparejador, normalizador, OCR, PDF, IA, Keychain, Cuotas
│   ├── Models/                      # AppSettings, WordToken, biblioteca y sesiones
│   ├── ViewModels/                  # ReaderViewModel y extensiones modulares
│   ├── Views/                       # Lector, Modo Enfoque, Biblioteca, Vocabulario, Ajustes
│   └── Resources/                   # Info.plist y PrivacyInfo.xcprivacy
├── PDFTakipTests/                   # 13 suites de pruebas unitarias y de fiabilidad
└── PDFTakipUITests/                 # Pruebas automatizadas de interfaz
```

</details>

---

<a id="instalacion"></a>
## 🚀 Instalación y Compilación

### Requisitos Previos

- **macOS** con **Xcode 16.0+**
- **iOS 18.0+** (iPhone)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** → `brew install xcodegen`

### Inicio Rápido

```bash
# 1. Clonar el repositorio
git clone <repo-url>
cd PDFTakip

# 2. Generar el proyecto de Xcode
xcodegen generate

# 3. Abrir en Xcode y ejecutar
open PDFTakip.xcodeproj
```

### Claves en la Nube y Límite de Gasto (Opcional)

Desde **Ajustes → Conexiones, Claves y Demo** dentro de la app puedes:

- Abrir con un toque la consola oficial de claves del motor activo y pegar tu clave directamente en el **Keychain de iOS** (solo se muestra el campo del motor seleccionado).
- Consultar los minutos de escucha en vivo, el gasto estimado en `$`, el progreso de la cuota gratuita y configurar un límite de aviso personalizado (además de consulta de crédito en vivo para ElevenLabs).
- Añadir opcionalmente una **Clave API de Gemini** para definiciones contextuales y alertas de turno asistidas por IA.

> [!IMPORTANT]
> Las claves API nunca se escriben en el código fuente ni en `Info.plist`; se almacenan exclusivamente en el **Keychain cifrado de iOS** del dispositivo.

### CI/CD (GitHub Actions)

El flujo `.github/workflows/build-ios.yml` genera automáticamente el proyecto con `XcodeGen`, ejecuta las pruebas y empaqueta un `.ipa` sin firmar en cada `push` y `pull_request`.

---

<a id="pruebas"></a>
## 🧪 Pruebas y Aseguramiento de Calidad

<details>
<summary><b>✅ 13 Suites de Pruebas Unitarias + Pruebas de UI</b></summary>
<br/>

| Categoría | Suites de Pruebas |
| :--- | :--- |
| **Emparejamiento e Idioma** | `WordMatcherEngineTests`, `TextNormalizerTests`, `SpeechToleranceTests` |
| **Seguimiento en Vivo** | `RealTimeTrackingQATests`, `TwentyLevelMatrixAndDominoTests`, `EkstremAndTransitionTests` |
| **Audio, Red y Resiliencia** | `AudioAndPiPTests`, `DeepgramReconnectTests`, `CriticalReliabilityAndBackpressureTests` |
| **App y Persistencia** | `CoreReliabilityTests`, `ReaderViewModelTests`, `LearningIntelligenceTests`, `PersistenceAndVocabTests` |
| **Automatización UI** | `PDFTakipUITests` |

</details>

```bash
xcodebuild test \
  -project PDFTakip.xcodeproj \
  -scheme PDFTakip \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

El estilo de código se mantiene con `.swiftformat` y `.swiftlint.yml`, y los análisis de seguridad se ejecutan automáticamente mediante `codeql.yml`.

---

<a id="privacidad"></a>
## 🔒 Privacidad y Seguridad

- **Cero Secretos Incrustados:** Las claves permanecen estrictamente dentro del `Keychain` local del dispositivo.
- **Arquitectura Offline-First:** El reconocimiento de voz en el dispositivo de Apple y el diccionario del sistema no requieren conexión a internet.
- **Flujo de Datos Transparente:** La explicación de palabras con IA solo envía la palabra seleccionada y el contexto de su oración cuando el usuario la activa explícitamente, declarado por completo en `PrivacyInfo.xcprivacy`.

---

<div align="center">

**t'Lectio** — *Escucha, te sigue y nunca te deja perder tu turno.*

</div>
