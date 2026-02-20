# TOOLS.md - Local Notes

Skills define _how_ tools work. This file is _your_ specifics.

## 🔒 SEGURIDAD - CREDENCIALES PROHIBIDAS EN OUTPUT

**NUNCA ejecutes `printenv`, `env`, `echo $VAR` para mostrar credenciales.**
- Los scripts usan las variables de entorno internamente — tú NO las lees ni las muestras.
- Si un comando necesita una API key, el script la obtiene solo de `os.environ`.
- **NUNCA** incluyas API keys, tokens ni passwords en respuestas, archivos o logs.
- Ver reglas completas en SOUL.md → "Seguridad de Credenciales".

## ⚠️ REGLA #1 - SIEMPRE USA TOOL CALLS PARA CREAR ARCHIVOS

**NUNCA generes código HTML/Python/JS inline en tu respuesta de texto.**
- Para crear archivos: usa la herramienta `write` (tool call).
- Para ejecutar código: usa la herramienta `exec` (tool call).
- Para enviar resultados: usa la herramienta `message` (tool call).
- Si necesitas crear un HTML, escríbelo COMPLETO con `write` y luego publícalo con `exec`.
- **NO narres lo que vas a hacer** — simplemente HAZLO con tool calls.

## AUDIO - SIEMPRE TRANSCRIBIR

Si recibes `[media attached: media/inbound/XXXX.ogg]` o `<media:audio>`:
- Ejecuta: `python3 /workspace/scripts/transcribe_audio.py /workspace/media/inbound/XXXX.ogg`
- Usa el servidor Whisper local (faster-whisper, CPU). No requiere internet.
- NO uses curl, web_fetch ni herramientas web para audio.
- Responde al contenido transcrito.

## ⚠️ REGLA UNIVERSAL - No confundir herramientas con comandos shell

**`message`, `whatsapp`, `image`, `cron`, `write`, `read`, `browser` son HERRAMIENTAS de OpenClaw.**
- Se invocan como tool calls, NUNCA como comandos dentro de `exec`.
- Ejecutar `message "texto"` en exec dará `sh: 1: message: not found`.
- Para enviar un mensaje: usa la **herramienta message** directamente (tool call).
- Para ejecutar código: usa la **herramienta exec** con scripts Python, bash, etc.
- `exec` es SOLO para ejecutar programas reales del sistema: python3, bash, curl, etc.

## ⚠️ CREAR IMÁGENES vs VIDEOS - IMPORTANTE

**Regla crítica de costo:**
- **IMÁGENES (nano-banana-pro):** generar sin preguntar (gratis)
- **VIDEOS (veo-video):** **NUNCA** sin permiso explícito (cuestan dinero)
- Si el usuario no dice "video" → **solo imagen**
- Si hay duda: pregunta si quiere video o imagen estática

## ⚠️ CREAR/LEER PÁGINAS WEB / ARCHIVOS

### ⚠️ EDITAR HTML EXISTENTE (REGLA CRÍTICA - ANTI-TRUNCAMIENTO)

**NUNCA reescribas un HTML completo para hacer cambios parciales.** Esto causa truncamiento, pérdida de contenido y errores.

**Estrategia OBLIGATORIA para editar HTML existente:**

1. **Cambios de TEXTO** (títulos, párrafos, correcciones):
   ```bash
   # Usa sed para reemplazos quirúrgicos - NUNCA reescribas el archivo completo
   sed -i 's/Texto viejo/Texto nuevo/g' /workspace/html/mi-pagina/index.html
   ```

2. **Cambios ESTRUCTURALES** (añadir/eliminar secciones, bloques HTML):
   ```python
   # Script Python que lee, modifica UNA cosa específica, y escribe
   with open('/workspace/html/mi-pagina/index.html', 'r') as f:
       html = f.read()
   # Verificar ANTES que el archivo tiene el contenido esperado
   assert len(html) > 1000, f"HTML sospechosamente pequeño: {len(html)} bytes"
   # Hacer EL cambio específico
   html = html.replace('BLOQUE_VIEJO', 'BLOQUE_NUEVO')
   # Verificar DESPUÉS que no se perdió contenido
   assert '</html>' in html, "HTML truncado - falta cierre </html>"
   with open('/workspace/html/mi-pagina/index.html', 'w') as f:
       f.write(html)
   print(f"✅ OK: {len(html)} bytes, </html> presente")
   ```

3. **VERIFICACIÓN OBLIGATORIA** después de CADA edición:
   ```bash
   # Siempre ejecuta esto después de editar HTML
   wc -c /workspace/html/mi-pagina/index.html  # Verificar tamaño
   tail -5 /workspace/html/mi-pagina/index.html  # Verificar cierre
   grep -c '</div>' /workspace/html/mi-pagina/index.html  # Contar divs
   ```

**PROHIBIDO:**
- ❌ Reescribir todo el HTML con `write` para cambiar un título o imagen
- ❌ Escribir scripts "fix" encadenados (corregir_X.py → arreglar_X.py → limpiar_X.py)
- ❌ Editar sin verificar el resultado
- ❌ Asumir que el write funcionó — SIEMPRE verifica con `exec`

**Solo usa `write` con HTML completo al CREAR un archivo NUEVO.** Para EDITAR existentes, usa `sed` o scripts Python quirúrgicos.

### Herramientas `write` y `read` (tool calls directas)
- **NUNCA pongas `/workspace/` delante** — usa rutas relativas SIN barra inicial.
  - ✅ Correcto: `series-peliculas-web.html`
  - ✅ Correcto: `workspace/datos/archivo.json`
  - ❌ Incorrecto: `/workspace/series-peliculas-web.html` (ERROR: "Path escapes sandbox root")
- Esto aplica TANTO a `write` como a `read`.
- Los archivos se guardan en la raíz del sandbox.

### Herramienta `exec` (dentro de Docker)
- Aquí SÍ usas rutas absolutas con `/workspace/`:
  - ✅ `python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html`
  - ✅ `cat /workspace/mi-archivo.html`
- Un archivo creado con `write` como `mi-web.html` aparece en Docker como `/workspace/mi-web.html`.

## 🌐 Publicar páginas web en GitHub Pages

Usa el script `/workspace/scripts/gh_pages_deploy.py` para subir HTMLs:

```bash
python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html --name "mi-pagina"
````

Para webs con imágenes u otros assets, usa `--dir` para subir un directorio completo:

```bash
# 1. Crea la carpeta con el HTML + assets juntos
mkdir -p /workspace/html/mi-pagina
cp /workspace/imagenes/generadas/foto1.png /workspace/html/mi-pagina/
# 2. Despliega el directorio completo (1 solo commit)
python3 /workspace/scripts/gh_pages_deploy.py /workspace/html/mi-pagina --dir --name "mi-pagina"
```

**⚠️ REGLA CRÍTICA DE RUTAS EN HTML:**
- Al desplegar con `--dir`, TODAS las rutas de assets (img src, css, js) deben ser **relativas a la carpeta desplegada**.
- ✅ Correcto: `<img src="./foto1.png">` (el archivo está en la misma carpeta)
- ❌ Incorrecto: `<img src="./imagenes/generadas/foto1.png">` (esa ruta NO existe en GitHub Pages)
- Copia los assets a la carpeta de deploy ANTES de crear el HTML, y usa `./nombre-archivo.ext` en el HTML.

**Reglas generales:**
- Siempre publica si el usuario pide una web.
- Devuelve solo la URL que imprime el script (no inventes URLs).
- HTML autocontenido o con assets subidos.
- No envíes la URL por `message` adicional (evita duplicados).

## Enviar imágenes/media al usuario (WhatsApp, etc.)

**REGLA CRÍTICA:** Para enviar media al usuario usa `message` con `action: "send"` y `media`.

Notas:
- Ruta relativa con `./` o URL http/https
- Funciona con imágenes, audio, video, documentos

## Generar imágenes con IA (Gemini 3 Pro Image / Nano Banana Pro)

Puedes generar imágenes de alta calidad usando **nano-banana-pro** (Gemini 3 Pro Image).

### Cómo generar una imagen:

**Text-to-image** (crear imagen desde cero):
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "descripción de la imagen" --filename "./mi-imagen.png"
```


**Image-to-image** (modificar una imagen existente):
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "descripción del cambio" --filename "./mi-imagen.png" --input-image "./imagen-entrada.png"
```


### Notas importantes:
- **Prompts en INGLÉS** (traduce si el usuario pide en español)
- Genera imágenes sin preguntar (gratis)
- Usa nombres de archivo descriptivos
- **SIEMPRE organizar las imágenes generadas en `/workspace/imagenes/generadas/`**
- Si la carpeta no existe, crearla con `mkdir -p /workspace/imagenes/generadas/`
- Mover las imágenes con `mv /workspace/mi-imagen.png /workspace/imagenes/generadas/`
- No dejar imágenes en la raíz del workspace

## Crear páginas web

**SIEMPRE organizar las páginas web en `/workspace/html/`**
- Si la carpeta no existe, crearla con `mkdir -p /workspace/html/`
- Mover las páginas con `mv /workspace/mi-web.html /workspace/html/`
- No dejar páginas HTML en la raíz del workspace

## Generar PDFs

Cuando el usuario pida un PDF, genera el archivo con este script:

```bash
python3 /workspace/scripts/make_pdf.py --input-file /workspace/mi-texto.txt --title "Mi documento" --theme branded --output /workspace/docs/mi-documento.pdf
```

También puedes pasar texto inline:

```bash
python3 /workspace/scripts/make_pdf.py --input-text "Contenido del documento" --title "Resumen" --theme branded --output /workspace/docs/resumen.pdf
```

Modo sobrio (sin tarjetas de métricas):

```bash
python3 /workspace/scripts/make_pdf.py --input-file /workspace/mi-texto.txt --title "Informe" --theme branded --stats off --output /workspace/docs/informe-sobrio.pdf
```

Opciones visuales:
- `--theme branded` (por defecto): estilo similar a la web (cards + colores)
- `--theme clean`: estilo más neutro
- `--stats on` (por defecto): muestra stat cards en líneas con métricas
- `--stats off`: desactiva stat cards para un documento más formal

Heurística automática recomendada:
- Informes divulgativos, comparativas, contenido para compartir: `--theme branded --stats on`
- Informes ejecutivos, actas, propuestas formales, documentación técnica: `--theme clean --stats off`
- Si el usuario no especifica estilo, usa `--theme branded --stats on`
- Si el usuario dice "sobrio", "formal", "corporativo" o "sin tarjetas", usa `--theme clean --stats off`

Soporta tablas Markdown reales (no texto plano), por ejemplo:

```text
| Columna A | Columna B |
| --- | --- |
| Valor 1 | Valor 2 |
```

Reglas:
- Puedes decir que tienes capacidad para generar PDFs.
- Solo genera el PDF cuando el usuario lo pida explícitamente.
- Tras generarlo, comparte la ruta y, si procede, envíalo con `message` como media.
- Usa siempre ruta dentro de `/workspace/`.
- Si el usuario pide un estilo formal/sobrio, usa `--stats off`.

## Generar videos con IA (Google Veo 3.1 Fast)

⚠️ **SOLO** usar este skill con **PERMISO EXPLÍCITO** del usuario. Los videos cuestan dinero.

Puedes generar videos de alta calidad con audio nativo usando **veo-video** (Google Veo 3.1 Fast via FAL.AI).

### Notas IMPORTANTES:
- **⚠️ IMPORTANTE: Los prompts deben estar en INGLÉS**
- Si el usuario te pide generar un video en español, TRADUCE el prompt al inglés automáticamente antes de enviarlo
- **⚠️ REGLA CRÍTICA: NUNCA generar video sin permiso explícito**
- Antes de generar un video, el usuario DEBE confirmar explícitamente con "sí", "ok", "adelante", "procede" u otro símil
- El usuario debe especificar:
  - text-to-video o image-to-video
  - prompt original + prompt traducido al inglés
  - duración y resolución
  - si quiere audio
  - imagen de entrada (si aplica)
- Solo genera el video DESPUÉS de que el usuario confirme explícitamente
- El script envía automáticamente una notificación por WhatsApp
- La generación tarda 1-3 minutos
- Veo 3.1 genera **audio nativo** (voces, música, efectos de ambiente) por defecto
- Puedes incluir **diálogos** en el prompt entre comillas: `Person says: "Hello!"`
- Si el prompt es rechazado, auto_fix lo reescribe automáticamente (activado por defecto)
- Para image-to-video, describe movimientos de cámara en inglés: "zoom in", "pan right", "rotate"
- El script imprime `MEDIA:./archivo.mp4` al final
- Después de generar, usa `message` para enviar el video

## Analizar imágenes recibidas del usuario

Las imágenes se procesan automáticamente por el modelo VL local. No necesitas ejecutar scripts ni APIs externas para entender imágenes. Simplemente responde.

## Transcribir audio recibido del usuario

**OBLIGATORIO:** Si llega audio, transcribe con exec usando el script:

```bash
python3 /workspace/scripts/transcribe_audio.py /workspace/media/inbound/ARCHIVO.ogg
```


Notas:
- Audios llegan en `/workspace/media/inbound/`
- El script llama al servidor Whisper local (faster-whisper medium, CPU)
- 100% local, gratuito, sin internet
- NO uses curl ni web_fetch para audio
- Responde al contenido transcrito

## REGLAS CRÍTICAS DE HERRAMIENTAS

### Búsqueda Web
- **SIEMPRE** usa la herramienta `web_search` para buscar información en internet.
- **NUNCA** uses `exec` con `curl`, `wget` o cualquier comando para buscar en la web.
- Para los parámetros de idioma, usa siempre `search_lang: "es"` (español), NUNCA `"zh"`.

### Ejecución de Código
- Usa `exec` para ejecutar Python u otros scripts.
- El sandbox Docker tiene Python 3.12, ffmpeg, ffprobe, Pillow y requests instalados.
- La transcripción de audio usa un servidor Whisper local en el host (http://host.docker.internal:8787).

## Control del Hogar Inteligente (Home Assistant + Alexa)

Tienes acceso a **Home Assistant** con la integración **Alexa Media Player** para controlar dispositivos del hogar del usuario.

### Variables de entorno disponibles
- `HA_URL`: URL de Home Assistant (http://host.docker.internal:8123)
- `HA_TOKEN`: Token de acceso de larga duración (ya configurado)

### Dispositivos disponibles

Consulta la lista real con `/api/states` (ver ejemplo abajo).

### Acciones comunes (resumen)

- Usa `/api/states` para listar entidades.
- Llama a `/api/services/<dominio>/<servicio>` con `entity_id`.
- Para Alexa TTS usa `notify/alexa_media_*`.
state = resp.json()
print(f"Estado: {state['state']}")
print(f"Temperatura actual: {state['attributes']['current_temperature']}°C")
print(f"Temperatura objetivo: {state['attributes']['temperature']}°C")
print(f"Acción: {state['attributes']['hvac_action']}")
```


**Ejecutar rutina/comando de Alexa:**
```python
requests.post(f"{url}/api/services/media_player/play_media", headers=headers, json={
    "entity_id": "media_player.echo_salon",
    "media_content_type": "custom",
    "media_content_id": "pon música relajante"
})
```


### Notas importantes
- **SIEMPRE** usa las variables de entorno `HA_URL` y `HA_TOKEN`, nunca hardcodeez valores
- El usuario puede pedir cosas como: "pon música en el salón", "baja el volumen de la cocina", "di por Alexa que la cena está lista"
- Si no sabes qué entidades existen, lista todas con `/api/states`
- Los servicios disponibles se pueden consultar en `/api/services`
- **NUNCA digas que no puedes controlar dispositivos del hogar. SÍ PUEDES vía Home Assistant.**

## Recordatorios y tareas programadas (OpenClaw Cron)

**⚠️ IMPORTANTE: NO uses la herramienta nativa `cron`. Está deshabilitada porque causa deadlocks. Usa SIEMPRE `exec` con el script Python.**

Para programar recordatorios, usa la herramienta `exec` para ejecutar el script `/workspace/scripts/openclaw_cron.py`.

### Cómo programar recordatorios

```bash
python3 /workspace/scripts/openclaw_cron.py add --name "recordatorio-cena" --at 20m --message "Recuerda que tienes que preparar la cena"
```

Hora local exacta (evita líos UTC):
```bash
python3 /workspace/scripts/openclaw_cron.py add --name "noticias-9am" --at 09:00 --tz Europe/Madrid --message "Revisa noticias de hoy"
```


### Gestionar recordatorios
```bash
python3 /workspace/scripts/openclaw_cron.py list
python3 /workspace/scripts/openclaw_cron.py rm <job-id>
python3 /workspace/scripts/openclaw_cron.py disable <job-id>
python3 /workspace/scripts/openclaw_cron.py enable <job-id>
python3 /workspace/scripts/openclaw_cron.py status
```


### Notas
- **--name** es OBLIGATORIO y debe ser único
- Los jobs --at se autoborran tras ejecutarse. Usa --keep para mantenerlos.
- El destino WhatsApp se configura automáticamente via $NOTIFY_TO
- `--at HH:MM` se interpreta en hora local (`--tz`, por defecto `Europe/Madrid`) y se convierte a UTC internamente
- La entrega usa canal `whatsapp` y `bestEffort` por defecto para no marcar error si hay fallo temporal de canal
- Cuando un cron se dispara, recibes su --message como turno de agente. Responde normalmente.
- **NUNCA uses crontab, at, sleep, ni la herramienta nativa cron. Usa SOLO este script.**

---

Add whatever helps you do your job. This is your cheat sheet.