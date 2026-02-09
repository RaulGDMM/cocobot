# TOOLS.md - Local Notes

Skills define _how_ tools work. This file is for _your_ specifics.

## ⚠️ REGLA UNIVERSAL - No confundir herramientas con comandos shell

**`message`, `whatsapp`, `image`, `cron`, `write`, `read`, `browser` son HERRAMIENTAS de OpenClaw.**
- Se invocan como tool calls, NUNCA como comandos dentro de `exec`.
- Ejecutar `message "texto"` en exec dará `sh: 1: message: not found`.
- Para enviar un mensaje: usa la **herramienta message** directamente (tool call).
- Para ejecutar código: usa la **herramienta exec** con scripts Python, bash, etc.
- `exec` es SOLO para ejecutar programas reales del sistema: python3, bash, curl, etc.

## ⚠️ CREAR IMÁGENES vs VIDEOS - IMPORTANTE

**⚠️ REGLA CRÍTICA DE DINERO:**
- **IMÁGENES (nano-banana-pro):** SIEMPRE generar sin preguntar (son gratuitas)
- **VIDEOS (veo-video):** **NUNCA** generar sin permiso explícito del usuario (cuestan dinero)
- **SOLO** generar video si el usuario dice explícitamente: "genera un video", "crea un video", "ponle video", "haz un video", etc.
- Si no se especifica "video", "video", "video", "video", "video" → **SOLO generar IMAGEN**
- Los videos cuestan dinero: 8 segundos ≈ $1.00 con audio, ≈ $0.65 sin audio
- Si el usuario pide algo que parezca una imagen pero con movimiento → **preguntar primero** si quiere video o animación

**Ejemplos claros:**
✅ "Genera una imagen de..." → IMAGEN (ok)
✅ "Crea una imagen..." → IMAGEN (ok)
✅ "Haz un meme..." → IMAGEN (ok)
✅ "Dibuja..." → IMAGEN (ok)
❌ "Genera un video..." → VIDEO (requiere confirmación)
❌ "Ponle video..." → VIDEO (requiere confirmación)
❌ "Haz un video..." → VIDEO (requiere confirmación)
❌ "Animar la imagen..." → VIDEO (requiere confirmación)
❌ "Crea un video de..." → VIDEO (requiere confirmación)

**Si hay DUDA:**
- Preguntar: "¿Quieres que genere un video o solo una imagen estática?"
- Esperar confirmación antes de generar video

## ⚠️ Crear páginas web / archivos HTML

### Herramienta `write` (tool call directa)
- **NUNCA pongas `/workspace/` delante** — usa rutas relativas SIN barra inicial.
  - ✅ Correcto: `series-peliculas-web.html`
  - ✅ Correcto: `workspace/datos/archivo.json`
  - ❌ Incorrecto: `/workspace/series-peliculas-web.html` (ERROR: "Path escapes sandbox root")
- Los archivos se guardan en la raíz del sandbox.

### Herramienta `exec` (dentro de Docker)
- Aquí SÍ usas rutas absolutas con `/workspace/`:
  - ✅ `python3 /workspace/gh_pages_deploy.py /workspace/mi-web.html`
  - ✅ `cat /workspace/mi-archivo.html`
- Un archivo creado con `write` como `mi-web.html` aparece en Docker como `/workspace/mi-web.html`.

## 🌐 Publicar páginas web en GitHub Pages

**Puedes publicar páginas web y enviar el enlace real al usuario.**

Usa el script `/workspace/gh_pages_deploy.py` para subir HTMLs a GitHub Pages:

```bash
python3 /workspace/gh_pages_deploy.py /workspace/mi-web.html --name "nombre-de-la-pagina"
````

Con assets (imágenes, CSS, etc.):
```bash
python3 /workspace/gh_pages_deploy.py /workspace/mi-web.html --name "mi-pagina" --assets /workspace/img1.png /workspace/style.css
````

El script devuelve la URL pública, por ejemplo:
`https://raulgdmm.github.io/openclaw-pages/pages/nombre-de-la-pagina/`

**Reglas:**
- Cuando el usuario pida una página web, SIEMPRE publícala con este script.
- Tras publicar, incluye la URL en tu respuesta de texto normal. **NO uses además la herramienta `message` para enviar la URL por separado** — eso causa mensajes duplicados.
- El HTML debe ser **autocontenido** (CSS inline, sin referencias a archivos locales que no subas como assets).
- Para imágenes, tienes dos opciones:
  1. Súbelas como assets con `--assets`
  2. Usa URLs públicas de internet o base64 embebido en el HTML
- GitHub Pages puede tardar ~30 segundos en publicar. Avisa al usuario.
- **NO inventes URLs** — usa SOLO la URL que devuelve el script.

## Enviar imágenes/media al usuario (WhatsApp, etc.)

**REGLA CRÍTICA: Para enviar archivos multimedia al usuario, usa la herramienta `message` con action "send" y el parámetro media.**

Llama a la herramienta `message` con estos parámetros:
- **action**: "send"
- **message**: El texto/caption que acompaña la imagen
- **media**: La ruta al archivo relativa al workspace (ej: "./gato-robot.png")

Ejemplo: enviar gato-robot.png
`json
{
  "action": "send",
  "message": "¡Aquí tienes tu gato robot! 🐱🤖",
  "media": "./gato-robot.png"
}
`

Notas:
- La ruta debe ser relativa con ./ delante
- También acepta URLs http/https
- Funciona con imágenes, audio, video y documentos
- NUNCA digas que no puedes enviar archivos. SÍ PUEDES con la herramienta message.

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

### Opciones disponibles:

- `--prompt` / `-p`: Descripción de la imagen (requerido). Puede incluir estilo, personajes, etc.
- `--filename` / `-f`: Nombre del archivo de salida (requerido, usar `.png` o `.jpg`)
- `--input-image` / `-i`: Ruta a imagen de entrada para image-to-image (opcional)
- `--style` / `-s`: Estilo (ej: "anime", "realista", "cartoon", "pixel art")
- `--aspect-ratio` / `-a`: Formato: `1:1` (cuadrado), `16:9` (horizontal), `9:16` (vertical)
- `--resolution` / `-r`: Resolución (1K por defecto)

### Ejemplos:

**Text-to-image** - Imagen de gato robot:
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "a cute cat robot celebrating triumphantly, anime style, confident smile, raised arms, victory pose" --filename "./gato-triunfo.png"
```

**Image-to-image** - Modificar imagen existente:
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "add a superhero cape and make it glow" --filename "./mascota-superhero.png" --input-image "./mascota.jpg"
```

**Text-to-image** - Imagen vertical para stories:
```bash
uv run /workspace/skills/nano-banana-pro/scripts/generate_image.py --prompt "a cat looking at the moon, dreamy atmosphere, anime style, vertical format" --filename "./gato-moon.png" --aspect-ratio 9:16
```

### Notas importantes:
- **Los prompts deben estar en INGLÉS** (Gemini funciona mejor con inglés)
- Si el usuario te pide generar una imagen en español, TRADUCE el prompt al inglés automáticamente antes de enviarlo
- **SIEMPRE** generar imágenes sin preguntar (son gratuitas)
- Usa nombres de archivo descriptivos: `2026-02-07-15-30-gato.png`
- El archivo se guarda en `/workspace/cocobot triunfo.png` dentro de Docker
- NUNCA digas que no puedes generar imágenes. SÍ PUEDES con este skill.

## Generar videos con IA (Google Veo 3.1 Fast)

⚠️ **SOLO** usar este skill con **PERMISO EXPLÍCITO** del usuario. Los videos cuestan dinero.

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

- `--prompt` / `-p`: Descripción del video (requerido). Puede incluir diálogos entre comillas. **DEBE estar en INGLÉS**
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


### Notas IMPORTANTES:
- **⚠️ IMPORTANTE: Los prompts deben estar en INGLÉS**
- Si el usuario te pide generar un video en español, TRADUCE el prompt al inglés automáticamente antes de enviarlo
- **⚠️ REGLA CRÍTICA: NUNCA generar video sin permiso explícito**
- Antes de generar un video, el usuario DEBE confirmar explícitamente con "sí", "ok", "adelante", "procede" u otro símil
- El usuario debe especificar:
  - Si es **text-to-video** o **image-to-video**
  - El **prompt original** del usuario (en español si lo pidió así)
  - El **prompt traducido al inglés** que enviarás a la API
  - La **duración** (4s, 6s u 8s)
  - La **resolución** (720p o 1080p) y el **formato** (16:9, 9:16, 1:1) si aplica
  - Si quiere **audio** (sí por defecto) o sin audio (más barato)
  - Si es image-to-video, indica **qué imagen** usarás (nombre del archivo)
  - El **precio estimado**: 4s ≈ $0.50, 6s ≈ $0.75, 8s ≈ $1.00 (con audio) o 4s ≈ $0.35, 6s ≈ $0.50, 8s ≈ $0.65 (sin audio)
- Solo genera el video DESPUÉS de que el usuario confirme explícitamente
- El script envía automáticamente una notificación por WhatsApp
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
python3 /workspace/scripts/analyze_image.py /workspace/media/inbound/ARCHIVO.jpg
```


**Con pregunta personalizada** (si el usuario pregunta algo específico sobre la imagen):
```bash
python3 /workspace/scripts/analyze_image.py /workspace/media/inbound/ARCHIVO.jpg --prompt "¿Cuántas personas hay en esta imagen?"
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
- El sandbox Docker tiene Python 3.12, ffmpeg, ffprobe, speech_recognition, pydub, google-genai (Gemini API), Pillow y requests instalados.

## Control del Hogar Inteligente (Home Assistant + Alexa)

Tienes acceso a **Home Assistant** con la integración **Alexa Media Player** para controlar dispositivos del hogar del usuario.

### Variables de entorno disponibles
- `HA_URL`: URL de Home Assistant (http://host.docker.internal:8123)
- `HA_TOKEN`: Token de acceso de larga duración (ya configurado)

### Dispositivos disponibles (media_player.*)

| Entity ID | Nombre | Tipo |
|-----------|--------|------|
| `media_player.echo_salon` | Echo Salón | Echo (altavoz) |
| `media_player.echo_cocina` | Echo Cocina | Echo Dot Clock Gen5 |
| `media_player.echo_dot_de_mama` | Echo Dot de Mamá | Echo Dot Clock Gen4 |
| `media_player.echo_spot_de_raul` | Echo Spot de Raúl | Echo Spot |
| `media_player.fire_tv_cube_de_raul` | Fire TV Cube de Raúl | Fire TV |
| `media_player.denon_avr_x1700h` | Denon AVR-X1700H | Amplificador AV |
| `media_player.raul_s_lg_webos_2024_tv` | LG TV de Raúl | Smart TV |
| `media_player.cocina` | Cocina | Speaker Group |
| `media_player.dormitorio` | Dormitorio | Speaker Group |
| `media_player.en_todas_partes` | En todas partes | Speaker Group |
| `media_player.sistema_de_sonido` | Sistema de sonido | Speaker Group |
| `media_player.sonido_cocina` | Sonido Cocina | Speaker Group |
| `media_player.tele` | Tele | Media Player |
| `climate.calefaccion_mts200b_main_channel` | Calefacción (mts200b) | Termostato Meross |

### Cómo usar la API de Home Assistant

Usa `exec` con Python y `requests`. Ejemplo genérico:

```python
import requests, os
url = os.environ["HA_URL"]
token = os.environ["HA_TOKEN"]
headers = {"Authorization": f"Bearer {token}", "Content-Type": "application/json"}

# Ejemplo: llamar un servicio
resp = requests.post(f"{url}/api/services/{dominio}/{servicio}", headers=headers, json={"entity_id": "media_player.xxx"})
print(resp.status_code, resp.text)
```


### Acciones comunes

**Reproducir música/TTS en un Echo:**
```python
# Decir algo por un Echo (Text-to-Speech via Alexa)
requests.post(f"{url}/api/services/notify/alexa_media_echo_salon", headers=headers, json={
    "message": "Hola, esto es una prueba",
    "data": {"type": "tts"}
})
```


**Reproducir/pausar/stop:**
```python
requests.post(f"{url}/api/services/media_player/media_play", headers=headers, json={"entity_id": "media_player.echo_salon"})
requests.post(f"{url}/api/services/media_player/media_pause", headers=headers, json={"entity_id": "media_player.echo_salon"})
requests.post(f"{url}/api/services/media_player/media_stop", headers=headers, json={"entity_id": "media_player.echo_salon"})
```


**Cambiar volumen (0.0 a 1.0):**
```python
requests.post(f"{url}/api/services/media_player/volume_set", headers=headers, json={"entity_id": "media_player.echo_cocina", "volume_level": 0.5})
```


**Listar todas las entidades:**
```python
resp = requests.get(f"{url}/api/states", headers=headers)
for e in resp.json():
    if e["entity_id"].startswith("media_player.") or e["entity_id"].startswith("light.") or e["entity_id"].startswith("switch."):
        print(f"{e['entity_id']} => {e['attributes'].get('friendly_name','')} [{e['state']}]")
```


**Encender/apagar dispositivos (luces, enchufes, etc.):**
```python
requests.post(f"{url}/api/services/switch/turn_on", headers=headers, json={"entity_id": "switch.xxx"})
requests.post(f"{url}/api/services/light/turn_on", headers=headers, json={"entity_id": "light.xxx", "brightness": 255})
```


**Controlar el termostato Meross (Calefacción):**
```python
# Encender en modo calefacción
requests.post(f"{url}/api/services/climate/set_hvac_mode", headers=headers, json={
    "entity_id": "climate.calefaccion_mts200b_main_channel",
    "hvac_mode": "heat"
})

# Poner en modo auto
requests.post(f"{url}/api/services/climate/set_hvac_mode", headers=headers, json={
    "entity_id": "climate.calefaccion_mts200b_main_channel",
    "hvac_mode": "auto"
})

# Apagar la calefacción
requests.post(f"{url}/api/services/climate/set_hvac_mode", headers=headers, json={
    "entity_id": "climate.calefaccion_mts200b_main_channel",
    "hvac_mode": "off"
})

# Cambiar temperatura objetivo (5-35°C, pasos de 0.5°C)
requests.post(f"{url}/api/services/climate/set_temperature", headers=headers, json={
    "entity_id": "climate.calefaccion_mts200b_main_channel",
    "temperature": 22.0
})

# Ver estado actual
resp = requests.get(f"{url}/api/states/climate.calefaccion_mts200b_main_channel", headers=headers)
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
- **SIEMPRE** usa las variables de entorno `HA_URL` y `HA_TOKEN`, nunca hardcodees valores
- El usuario puede pedir cosas como: "pon música en el salón", "baja el volumen de la cocina", "di por Alexa que la cena está lista"
- Si no sabes qué entidades existen, lista todas con `/api/states`
- Los servicios disponibles se pueden consultar en `/api/services`
- **NUNCA digas que no puedes controlar dispositivos del hogar. SÍ PUEDES vía Home Assistant.**

## Recordatorios y tareas programadas (OpenClaw Cron)

**⚠️ IMPORTANTE: NO uses la herramienta nativa `cron`. Está deshabilitada porque causa deadlocks. Usa SIEMPRE `exec` con el script Python.**

Para programar recordatorios, usa la herramienta `exec` para ejecutar el script `/workspace/openclaw_cron.py`.

### Cómo programar recordatorios

**Recordatorio único (una vez):**
```bash
python3 /workspace/openclaw_cron.py add --name "recordatorio-cena" --at 20m --message "Recuerda que tienes que preparar la cena"
```


Más ejemplos de --at: `5m`, `1h`, `2h30m`, `"2026-02-08T09:50:00"` (ISO 8601 UTC)

**Recordatorio recurrente (cron expression) — solo este tipo acepta --tz:**
```bash
python3 /workspace/openclaw_cron.py add --name "buenos-dias" --cron "0 8 * * *" --tz "Europe/Madrid" --message "Buenos dias!" --keep
```


**Recordatorio recurrente (intervalo):**
```bash
python3 /workspace/openclaw_cron.py add --name "check-hourly" --every 1h --message "Check horario"
```


### Gestionar recordatorios
```bash
python3 /workspace/openclaw_cron.py list            # Ver todos
python3 /workspace/openclaw_cron.py rm <job-id>      # Eliminar (ID completo)
python3 /workspace/openclaw_cron.py disable <job-id>  # Desactivar
python3 /workspace/openclaw_cron.py enable <job-id>   # Reactivar
python3 /workspace/openclaw_cron.py status            # Estado del scheduler
```


### Notas
- **--name** es OBLIGATORIO y debe ser único
- Los jobs --at se autoborran tras ejecutarse. Usa --keep para mantenerlos.
- El destino WhatsApp se configura automáticamente via $NOTIFY_TO
- Cuando un cron se dispara, recibes su --message como turno de agente. Responde normalmente.
- **NUNCA uses crontab, at, sleep, ni la herramienta nativa cron. Usa SOLO este script.**

---

Add whatever helps you do your job. This is your cheat sheet.