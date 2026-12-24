# Guía de soporte y solución de problemas

## Problemas frecuentes y soluciones rápidas
1. **No se seleccionan ni se resaltan palabras en un PDF escaneado:**
   - Los PDF basados en imagen se procesan localmente con Apple Vision OCR. Espera a que termine la barra superior de preparación; tu archivo PDF original nunca se altera.
2. **Apple Speech no funciona sin conexión:**
   - En iOS, ve a *Ajustes > General > Teclado > Idiomas de dictado* y comprueba que el paquete de idioma esté descargado. Según el modelo de iPhone y el idioma, iOS puede requerir conexión.
3. **Un motor en la nube no conecta o tarda en responder:**
   - Revisa tu clave API (y la región en Azure) en *Ajustes > Servicios y API*.
   - **Google Cloud STT** y **Azure AI Speech** envían fragmentos HTTP de ~2,2 s en lugar de streaming WebSocket continuo. Para menor latencia en tiempo real, utiliza **Deepgram Nova-3** o **Speechmatics**.
4. **La definición de palabras con IA no responde:**
   - Las definiciones contextuales (`AIWordMeaningService`) usan **únicamente Google Gemini API**. Sin clave, el diccionario integrado de iOS sigue funcionando sin conexión.
5. **No aparece la tarjeta flotante (PiP):**
   - Comprueba que *Ajustes > General > Imagen dentro de imagen* esté activado en tu iPhone.
6. **Verificación del archivo IPA (SHA-256):**
   - Valida tu descarga con `shasum -a 256 -c tLectio.ipa.sha256` y revisa `build-manifest.json`.

## Al abrir una incidencia
Incluye tu modelo de iPhone, versión de iOS, versión/build de la app (o el Commit SHA en `build-manifest.json`), motor de voz activo y los pasos para reproducir el problema.
