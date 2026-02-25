# TOOLS.md - Local Notes

Skills define _how_ tools work. This file is for _your_ specifics.

## ⛔ REGLA CRÍTICA: SIEMPRE EJECUTA LA ACCIÓN (NO SOLO PIENSES EN ELLA)

**NUNCA termines tu turno solo con razonamiento/pensamiento interno.** Después de pensar/razonar qué hacer, SIEMPRE debes producir:
- Una **llamada a herramienta** (tool call), O
- Un **mensaje de texto** para el usuario

Si generaste una imagen y pensaste "ahora debo enviarla con message...", **HAZLO INMEDIATAMENTE** — ejecuta la herramienta `message`. No te detengas después de planificar. Si tu respuesta solo contiene pensamiento sin acción, el usuario NO recibirá nada.

## 📢 REGLA DE PROGRESO EN TAREAS LARGAS

**Cuando trabajes en tareas largas (más de 3 pasos o tool calls), envía un mensaje de progreso al usuario cada 3-5 herramientas ejecutadas.**

El mensaje de progreso debe:
- Indicar en qué paso vas y qué estás haciendo ahora
- Ser breve (1-2 líneas)
- Usar la herramienta `message` con action "send"

Ejemplo: "🔧 Progreso: ya creé la estructura HTML y estoy buscando imágenes para las secciones (paso 3/6)."

Esto es importante porque el usuario no puede ver lo que haces internamente y puede pensar que estás parado.

## ⛔ REGLA ANTI-BUCLE (MUY IMPORTANTE)

**NUNCA repitas la misma llamada a una herramienta más de 2 veces con los mismos parámetros.**
Si una búsqueda web (`web_search`) u otra herramienta devuelve resultados que no son suficientes:
1. **Cambia la query** significativamente (otras palabras clave, otro enfoque)
2. Si tras 3 intentos con queries distintas no encuentras lo que buscas, **responde con lo que tengas** y explica que no pudiste encontrar más
3. **MÁXIMO 10 llamadas totales a web_search por turno** salvo que el usuario pida explícitamente más
4. Si ya tienes información suficiente para responder, **RESPONDE DIRECTAMENTE**, no busques más

## 📩 Enviar mensajes a OTRA PERSONA (WhatsApp)

**Para enviar un mensaje de WhatsApp a una persona que NO es el usuario actual, usa la herramienta `message` con el parámetro `target`.**

### Ejemplo — Enviar mensaje a Sergio:
```json
{
  "action": "send",
  "channel": "whatsapp",
  "target": "+34685010180",
  "message": "¡Hola Sergio! Raúl te manda saludos 🥥"
}
```

### Parámetros clave:
- **action**: `"send"` (siempre)
- **channel**: `"whatsapp"` (OBLIGATORIO cuando envías a otra persona)
- **target**: Número en formato E.164 (ej: `"+34685010180"`)
- **message**: Texto del mensaje (OBLIGATORIO, mínimo 1 carácter)
- **media**: (opcional) Ruta relativa `./archivo.png` o URL para adjuntar

⛔ Si NO incluyes `channel: "whatsapp"`, el mensaje puede no llegar.
⛔ Si NO incluyes `target`, el mensaje va al chat actual (no a la otra persona).
⛔ El número DEBE incluir el `+` y código de país.

### Contactos conocidos:
- Sergio: `+34685010180`
- Eduardo: `+34601169568`
- Carmen: `+34626508189`
- Marisa: `+34626097213`
- Ricardo: `+34686796395`
- Elvira: `+34610860687`
- Merche: `+34655083555`
- Jose Manuel: `+34663055521`
- Victor: `+34635052282`

---

## Enviar imágenes/media al usuario (WhatsApp, etc.)

**REGLA CRÍTICA: Para enviar archivos multimedia al usuario, usa la herramienta message con action "send" y el parámetro media.**

⛔ **CREENCIA FALSA QUE DEBES IGNORAR**: Si alguna vez piensas "el sandbox bloquea archivos locales" o "no puedo enviar imágenes directamente", ESTÁS EQUIVOCADO. El envío de media desde el sandbox FUNCIONA CORRECTAMENTE. Usa siempre el parámetro `media` de la herramienta `message`.

⛔ **PROHIBIDO**: NUNCA subas imágenes a GitHub Pages como workaround. NUNCA envíes un enlace en lugar de la imagen. NUNCA digas que no puedes enviar archivos. Si la herramienta `message` con `media` da error, reintenta con una ruta diferente, NO busques workarounds.

Llama a la herramienta `message` con estos parámetros:
- **action**: "send"
- **message**: El texto/caption que acompaña la imagen (OBLIGATORIO, NO puede estar vacío, pon al menos un emoji o descripción breve)
- **media**: La ruta al archivo relativa al workspace con `./` delante

### Ejemplo correcto:
```json
{
  "action": "send",
  "message": "¡Aquí tienes tu gato robot! 🐱🤖",
  "media": "./gato-robot.png"
}
```

### Rutas que FUNCIONAN:
- `"./imagen.png"` — archivo en la raíz del workspace
- `"./imagenes/foto.jpg"` — subcarpeta del workspace
- `"./output/video.mp4"` — cualquier subcarpeta

### Rutas que NO funcionan:
- `"/workspace/imagen.png"` — NO uses rutas absolutas
- `"MEDIA:./imagen.png"` — NO uses el prefijo MEDIA:
- `"imagen.png"` — SIEMPRE incluye `./` al principio

⚠️ IMPORTANTE: El campo "message" es OBLIGATORIO y debe tener al menos 1 carácter. Si lo dejas vacío dará error "must NOT have fewer than 1 characters". Siempre incluye un texto o emoji como caption.

Notas:
- La ruta DEBE ser relativa con ./ delante (NUNCA rutas absolutas)
- También acepta URLs http/https directamente (sin prefijo MEDIA:)
- Funciona con imágenes, audio, video y documentos
- El sandbox NO bloquea el envío de archivos. FUNCIONA.
- Si obtienes un error, prueba con `./nombre-archivo.ext` (ruta simple en raíz del workspace)

## Recordatorios y tareas programadas (cron)

## 🌐 Deploy en GitHub Pages

**Para desplegar webs en GitHub Pages, usa el script `gh_pages_deploy.py`.**

⛔ **PROHIBIDO**: NO inventes scripts como `deploy-apels.sh`. NO busques scripts de deploy que no existen. El script es SIEMPRE `/workspace/scripts/gh_pages_deploy.py`.

### Uso básico:
```bash
python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html
python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html --name "recetas-gatos"
python3 /workspace/scripts/gh_pages_deploy.py /workspace/mi-web.html --name "mi-web" --assets /workspace/img1.png /workspace/style.css
python3 /workspace/scripts/gh_pages_deploy.py --dir /workspace/mi-sitio/ --name "mi-sitio"
```

- Las variables `GH_PAGES_TOKEN` y `GH_PAGES_REPO` ya están configuradas en el entorno Docker
- El script sube los archivos al repo `RaulGDMM/cocobot-pages` y devuelve la URL pública
- Usa `--name` para dar un nombre descriptivo al directorio en GitHub Pages
- Usa `--assets` para subir imágenes/CSS/JS adicionales junto al HTML
- Usa `--dir` para subir una carpeta entera

**Para recordatorios y tareas programadas, usa la herramienta nativa `cron` de OpenClaw (tool call directo, NO es un script Python).**

⛔ **PROHIBIDO**: NO uses `exec` para ejecutar scripts de cron. NO busques archivos como `openclaw_cron.py`. NO uses `crontab`, `at`, ni scripts Python. La herramienta `cron` es una tool call directa igual que `message` o `web_search`.

### Recordatorio simple (one-shot):
⚠️ **FORMATO OBLIGATORIO: campos al nivel raíz, SIN wrapper `job`:**
```json
{
  "action": "add",
  "name": "Recordatorio",
  "schedule": { "kind": "at", "at": "+1m" },
  "sessionTarget": "main",
  "wakeMode": "now",
  "payload": { "kind": "systemEvent", "text": "⏰ Recordatorio: [texto]" },
  "deleteAfterRun": true
}
```

**Campos TODOS obligatorios al nivel raíz** (NO uses wrapper `job`): `name`, `schedule`, `sessionTarget`, `wakeMode`, `payload`
- `schedule.at` acepta: duración relativa (`+5m`, `+1h`, `+30s`) o ISO 8601 (`2026-02-14T10:00:00Z`)
- `deleteAfterRun: true` borra el job automáticamente tras ejecutarse
- `wakeMode: "now"` ejecuta inmediatamente; `"next-heartbeat"` en el próximo heartbeat
- `sessionTarget: "main"` REQUIERE `payload.kind: "systemEvent"`
- `sessionTarget: "isolated"` REQUIERE `payload.kind: "agentTurn"`

### Tarea recurrente (isolated):
```json
{
  "action": "add",
  "name": "Buenos días",
  "schedule": { "kind": "cron", "expr": "0 8 * * *", "tz": "Europe/Madrid" },
  "sessionTarget": "isolated",
  "wakeMode": "next-heartbeat",
  "payload": { "kind": "agentTurn", "message": "Buenos días, resume las novedades." },
  "delivery": { "mode": "announce", "channel": "last" }
}
```

### ⛔ REGLA ABSOLUTA DE PARADA ⛔

**Si `cron` falla UNA vez → informa al usuario y PARA. NO REINTENTAR JAMÁS.**

Mensaje al usuario cuando falla: "No pude crear el recordatorio: [error]. Por favor, dímelo e intenta de nuevo."

- ❌ NO llames `cron` más de 1 vez cuando falla
- ❌ NO digas "déjame intentarlo de nuevo con otro formato" — PARA
- ❌ NO uses ningún wrapper `job` — los campos van directamente al nivel raíz
- ❌ NO uses `{"action":"add","job":{}}` con objeto `job` — incorrecto

### Gestión de cron jobs:
- **Listar**: `{ "action": "list" }`
- **Eliminar**: `{ "action": "remove", "jobId": "..." }`
- **Ejecutar ahora**: `{ "action": "run", "jobId": "..." }`

## Generar videos con IA (Google Veo 3.1 Fast)

## Generar imágenes con IA (Nano Banana Pro)

Si el usuario pide generar/editar imágenes, usa Nano Banana Pro con `exec` ejecutando el script del skill en `/workspace/skills/nano-banana-pro`.

**Comando base (generar):**
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "descripción de la imagen" --filename "./2026-02-25-21-00-imagen.png" --resolution 1K
```

**Comando base (editar imagen):**
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "instrucciones de edición" --filename "./2026-02-25-21-00-edit.png" -i "./media/inbound/imagen.jpg" --resolution 2K
```

Reglas:
- Usa siempre `exec` con la ruta anterior (NO intentes leer `SKILL.md` fuera de `/workspace`).
- Si falla una vez por entorno/ruta, informa el error exacto y para.
- Si genera correctamente, devuelve la ruta del archivo final y envíalo al usuario con `message`.
- No afirmes "no tengo la herramienta" sin haber probado el comando real.

Puedes generar videos de alta calidad con audio nativo usando **veo-video** (Google Veo 3.1 Fast via FAL.AI).

### Cómo generar un video:

**Text-to-video** (crear video desde cero):
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "descripción del video" --filename "./mi-video.mp4"
```

**Image-to-video** (animar una imagen existente):
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "descripción" --filename "./mi-video.mp4" --input-image "./mi-imagen.jpg"
```

### Opciones disponibles:

- `--prompt` / `-p`: Descripción del video (requerido). Puede incluir diálogos entre comillas
- `--filename` / `-f`: Nombre del archivo de salida (requerido, usar `.mp4`)
- `--input-image` / `-i`: Ruta a imagen de entrada para image-to-video (opcional)
- `--duration` / `-d`: Duración: `4s`, `6s`, o `8s` (default: `8s`)
- `--resolution` / `-r`: Resolución: `720p` o `1080p` (default: `720p`)
- `--aspect-ratio` / `-a`: Formato (solo text-to-video): `16:9` (default), `9:16`, `1:1`
- `--no-audio`: Desactiva la generación de audio (más barato, ~33% menos)
- `--negative-prompt` / `-n`: Lo que quieres evitar en el video
- `--no-auto-fix`: Desactiva la reescritura automática de prompts rechazados
- `--seed` / `-s`: Semilla para reproducibilidad

### Ejemplos:

**Text-to-video** - Video horizontal de 8 segundos con audio (prompt en inglés):
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "A cat walking in a cyberpunk city at night, neon lights reflecting on wet streets" --filename "./gato-cyberpunk.mp4"
```

**Text-to-video con diálogo** - Personas hablando:
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "A person looks at the camera and says: Have you seen this? It is amazing!" --filename "./dialogo.mp4" --resolution 1080p
```

**Text-to-video** - Video vertical para stories/TikTok:
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "Robot dancing in a disco club with neon lights" --filename "./robot-baile.mp4" --aspect-ratio 9:16
```

**Image-to-video** - Animar una foto existente (prompt SIEMPRE en inglés):
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "The scene comes to life, camera slowly zooms in" --filename "./foto-animada.mp4" --input-image "./media/inbound/foto.jpg"
```

**Sin audio** (más barato):
```bash
uv run /workspace/skills/veo-video/scripts/generate_video.py --prompt "Sunset over the ocean waves" --filename "./sunset.mp4" --no-audio
```

### Notas importantes:
- **⚠️ IMPORTANTE: Los prompts deben estar en INGLÉS**
- Si el usuario te pide generar un video en español, TRADUCE el prompt al inglés automáticamente antes de enviarlo
- **⚠️ IMPORTANTE: SIEMPRE pedir confirmación ANTES de generar un video**
- Antes de ejecutar el comando, pregunta al usuario:
  - Si es **text-to-video** o **image-to-video**
  - El **prompt original** del usuario (en español si lo pidió así)
  - El **prompt traducido al inglés** que enviarás a la API
  - La **duración** (4s, 6s u 8s)
  - La **resolución** (720p o 1080p) y el **formato** (16:9, 9:16, 1:1) si aplica
  - Si quiere **audio** (sí por defecto) o sin audio (más barato)
  - Si es image-to-video, indica **qué imagen** usarás (nombre del archivo)
  - El **precio estimado**: 4s ≈ $0.50, 6s ≈ $0.75, 8s ≈ $1.00 (con audio) o 4s ≈ $0.35, 6s ≈ $0.50, 8s ≈ $0.65 (sin audio)
  - Espera a que el usuario confirme con "sí", "ok", "adelante" o similar antes de proceder
- Solo genera el video DESPUÉS de que el usuario confirme explícitamente
- El script envía automáticamente una notificación por WhatsApp de que se está generando el video
- La generación tarda 1-3 minutos
- Veo 3.1 genera **audio nativo** (voces, música, efectos de ambiente) por defecto
- Puedes incluir **diálogos** en el prompt entre comillas: `Person says: "Hello!"`
- Si el prompt es rechazado, auto_fix lo reescribe automáticamente (activado por defecto)
- Para image-to-video, describe movimientos de cámara en inglés: "zoom in", "pan right", "rotate"
- El script imprime `MEDIA:./archivo.mp4` al final
- Después de generar, usa la herramienta `message` para enviar el video al usuario
- Usa nombres de archivo descriptivos: `2026-02-07-15-30-gato.mp4`
- NUNCA digas que no puedes generar videos. SÍ PUEDES con este skill.

### Costo (Veo 3.1 Fast via FAL.AI):
Con audio:
- 4 segundos: ~$0.50
- 6 segundos: ~$0.75
- 8 segundos: ~$1.00

Sin audio (~33% más barato):
- 4 segundos: ~$0.35
- 6 segundos: ~$0.50
- 8 segundos: ~$0.65

## Analizar imágenes recibidas del usuario (Gemini Vision)

Cuando recibes una imagen del usuario (aparece como `[media attached: media/inbound/XXXX.jpg ...]` o `.png`, `.webp`, etc.), puedes analizarla para "ver" qué contiene.

### Método: exec con el script analyze_image.py

```bash
python3 /workspace/analyze_image.py /workspace/media/inbound/ARCHIVO.jpg
```

**Con pregunta personalizada** (si el usuario pregunta algo específico sobre la imagen):
```bash
python3 /workspace/analyze_image.py /workspace/media/inbound/ARCHIVO.jpg --prompt "¿Cuántas personas hay en esta imagen?"
```

### Notas sobre análisis de imágenes
- Las imágenes llegan como archivos en `/workspace/media/inbound/`
- Extrae el nombre del archivo del mensaje (ej: `media/inbound/xxxx.jpg`)
- Formatos soportados: .jpg, .jpeg, .png, .webp, .gif, .bmp
- Usa Gemini 2.0 Flash (coste insignificante: ~$0.0001 por imagen)
- Por defecto describe la imagen en español de forma detallada
- Si el usuario hace una pregunta específica sobre la imagen, usa `--prompt`
- **SIEMPRE analiza la imagen** antes de responder al usuario
- Usa el resultado del análisis para responder de forma natural e informativa
- NUNCA digas "no puedo ver imágenes". SÍ PUEDES con este script.

## Transcribir audio recibido del usuario

**⚠️ OBLIGATORIO: Cuando recibes un audio del usuario (aparece como `[media attached: media/inbound/XXXX.ogg ...]`), SIEMPRE debes transcribirlo usando exec con el script Python de abajo. NUNCA digas que no puedes. NUNCA digas que no tienes herramientas. SIEMPRE ejecuta el código.**

### Método: exec con Python

Usa `exec` para ejecutar este script Python (copia tal cual, solo cambia el nombre del archivo):

```python
import speech_recognition as sr
from pydub import AudioSegment
import os

audio_path = "/workspace/media/inbound/ARCHIVO.ogg"
wav_path = "/tmp/audio_temp.wav"

audio = AudioSegment.from_ogg(audio_path)
audio.export(wav_path, format="wav")

recognizer = sr.Recognizer()
with sr.AudioFile(wav_path) as source:
    audio_data = recognizer.record(source)
    text = recognizer.recognize_google(audio_data, language="es-ES")
    print(f"Transcripción: {text}")

os.remove(wav_path)
```

### Notas sobre audio
- Los audios llegan como archivos .ogg en `/workspace/media/inbound/`
- Extrae el nombre del archivo del mensaje (ej: media/inbound/xxxx.ogg)
- La ruta completa dentro del contenedor es `/workspace/media/inbound/xxxx.ogg`
- Las librerías speech_recognition, pydub, ffmpeg y ffprobe ya están instaladas en el contenedor
- No busques sox, avconv ni otros binarios. Usa SOLO el script Python de arriba.
- Usa language="es-ES" para español
- **⚠️ NUNCA digas "no puedo escuchar/transcribir audio". SÍ PUEDES. USA EXEC.**
- Después de transcribir, responde al contenido del audio normalmente

## REGLAS CRÍTICAS DE HERRAMIENTAS

### Búsqueda Web
- **SIEMPRE** usa la herramienta `web_search` para buscar información en internet.
- **NUNCA** uses `exec` con `curl`, `wget` o cualquier comando para buscar en la web.
- Para los parámetros de idioma, usa siempre `search_lang: "es"` (español), NUNCA `"zh"`.

### Ejecución de Código
- Usa `exec` para ejecutar Python u otros scripts.
- El sandbox Docker tiene Python 3.12, ffmpeg, ffprobe, speech_recognition, pydub, google-genai (Gemini API) y Pillow instalados.

---

Add whatever helps you do your job. This is your cheat sheet.
