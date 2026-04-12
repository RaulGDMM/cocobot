---
name: comfyui-local
description: Generate images locally through the Windows ComfyUI broker using the validated FLUX.1 Dev workflow.
metadata:
  {
    "openclaw":
      {
        "emoji": "🖼️",
        "requires": { "bins": ["uv"], "env": ["OPENCLAW_COMFYUI_LOCAL_BROKER_URL"] },
        "primaryEnv": "OPENCLAW_COMFYUI_LOCAL_BROKER_URL",
        "install":
          [
            {
              "id": "uv-brew",
              "kind": "brew",
              "formula": "uv",
              "bins": ["uv"],
              "label": "Install uv (brew)",
            },
          ],
      },
  }
---

# ComfyUI Local (FLUX.1 Dev)

Use the bundled script to generate images locally through the broker on the Windows host.

Before calling the script, always send a short confirmation message to the user with the `message` tool. Example: `Ok, voy a generar 3 imagenes en formato 16:9 de Cocobot persiguiendo un raton. Tardara un poco.`

Generate one image

```bash
uv run {baseDir}/scripts/generate_image.py --prompt "your image description" --filename "output.png"
```

Generate multiple images in one broker batch

```bash
uv run {baseDir}/scripts/generate_image.py --prompt "your image description" --filename "output.png" --count 3 --aspect 16:9
```

This creates `output-1.png`, `output-2.png`, `output-3.png` and keeps all requests inside the same broker batch. Do not call the script multiple times for a multi-image request.

Generate multiple images with different prompts

```bash
uv run {baseDir}/scripts/generate_image.py \
  --prompts-json '["prompt one", "prompt two", "prompt three"]' \
  --filename "output.png" \
  --aspect 16:9
```

Optional quality controls

```bash
uv run {baseDir}/scripts/generate_image.py \
  --prompt "your image description" \
  --filename "output.png" \
  --steps 24 \
  --guidance 3.5 \
  --aspect 16:9
```

Aspect ratio guide

- `--aspect 1:1` => `1024x1024`
- `--aspect 16:9` => `1280x720` (standard wide format, preferred over extra-wide cinematic sizes like `1920x512`)
- `--aspect 21:9` => `1536x640` (ultrawide / cinematic)
- `--aspect 3:2` => `1216x832`
- `--aspect 4:3` => `1152x896`
- `--aspect 5:4` => `1120x896`
- `--aspect 2:3` => `832x1216`
- `--aspect 4:5` => `896x1120`
- `--aspect 9:16` => `768x1344`

If the user asks for panoramic in the normal sense, use `--aspect 16:9`.
Use `--aspect 21:9` only when the user clearly asks for ultrawide or cinematic.
If the user asks for some other format or exact dimensions, use explicit `--width` and `--height`.

Examples:

```bash
uv run {baseDir}/scripts/generate_image.py --prompt "scene" --filename "output.png" --aspect 4:3
```

```bash
uv run {baseDir}/scripts/generate_image.py --prompt "scene" --filename "output.png" --width 1408 --height 1024
```

Broker configuration

- `OPENCLAW_COMFYUI_LOCAL_BROKER_URL` env var
- Optional timeout via `OPENCLAW_COMFYUI_LOCAL_TIMEOUT_SECONDS`
- Or set `skills."comfyui-local".env.*` in `~/.openclaw/openclaw.json`

Edit an existing image (Flux Kontext)

```bash
uv run {baseDir}/scripts/generate_image.py --image "./input.png" --prompt "Change the background to a sunset beach" --filename "./edited.png"
```

Edit with a second reference image

```bash
uv run {baseDir}/scripts/generate_image.py --image "./photo.png" --image2 "./style-ref.png" --prompt "Apply the style from the second image to the first" --filename "./styled.png"
```

In edit mode, `--aspect`/`--width`/`--height` are ignored (dimensions come from the input image). Default guidance is 2.5 (vs 3.5 for generation). You can override with `--guidance`.

Prompt tips for editing:
- Be specific: "Change the car color to red" instead of "make it red"
- Preserve explicitly: "Change the background to a beach while keeping the person in the same position"
- For style transfer: "Transform to oil painting with visible brushstrokes while maintaining the original composition"

Notes (images)

- This skill is local-only and uses the Windows broker plus ComfyUI.
- Text-to-image uses the FLUX.1 Dev workflow; image editing uses Flux Kontext Dev.
- Edit mode requires `--image` (local path). The script uploads it to the broker automatically.
- Historical broker download failures in prior chat turns may be stale. For a new text-to-image request, try this skill once in the current turn before concluding it is unavailable.
- The script saves the final PNG into the current workspace path you pass in `--filename`.
- For multi-image requests, prefer `--count` and optionally `--prompts-json` rather than multiple separate exec calls.
- After generation, send each image with the `message` tool using both `message` and `media`. Example: `{ "action": "send", "message": "Imagen 1 de 3", "media": "./output-1.png" }`.
- The `message` text field is required. Never call `message` without it.
- Do not read the image back; report the saved path only.

---

# ComfyUI Local — Video Generation (LTX 2.3)

Use the bundled script to generate videos locally through the broker on the Windows host.

Before calling the script, always send a short confirmation message to the user with the `message` tool. Example: `Ok, voy a generar un video de 5 segundos en 720p de un gato jugando. Tardará unos minutos.`

Text-to-Video (basic)

```bash
uv run {baseDir}/scripts/generate_video.py --prompt "A cat chasing a laser pointer across a living room" --filename "output.mp4"
```

Image-to-Video (animate a first frame)

```bash
uv run {baseDir}/scripts/generate_video.py --image "./first-frame.png" --prompt "The camera slowly zooms in while flowers sway in the wind" --filename "output.mp4"
```

Audio-conditioned video (the video follows the audio)

```bash
uv run {baseDir}/scripts/generate_video.py --audio "./music.mp3" --prompt "A DJ mixing tracks in a neon club" --filename "output.mp4"
```

Image + Audio (first frame + audio conditioning)

```bash
uv run {baseDir}/scripts/generate_video.py --image "./scene.png" --audio "./narration.wav" --prompt "The narrator describes the scene" --filename "output.mp4"
```

Custom duration, resolution, and aspect ratio

```bash
uv run {baseDir}/scripts/generate_video.py --prompt "A drone shot over a mountain range at sunset" --filename "output.mp4" --duration 10 --resolution 1080p --aspect 16:9
```

Optional quality controls

```bash
uv run {baseDir}/scripts/generate_video.py --prompt "description" --filename "output.mp4" --steps 24 --seed 42
```

Resolution presets

- `--resolution 480p` — Fast previews; good for testing prompts
- `--resolution 720p` — Default; good balance of quality and speed
- `--resolution 1080p` — Full HD; slower but best quality

Aspect ratio guide

- `--aspect 16:9` — Standard widescreen (default)
- `--aspect 4:3` — Classic TV / photo
- `--aspect 1:1` — Square (social media)
- `--aspect 9:16` — Vertical / mobile / stories
- `--aspect 3:4` — Vertical photo

Duration

- `--duration N` where N is 1–20 seconds (default 5)
- Internally converted to a valid LTX frame count (8k+1 formula)
- Longer videos use proportionally more VRAM and time

Prompt tips for video

- Describe **motion** explicitly: "A bird takes flight from a branch", "The camera pans left slowly"
- Include environment details: "in a sunlit forest", "during heavy rain at night"
- For image-to-video, describe what should **change** from the static image: "The water begins to flow", "Clouds drift across the sky"
- Prompts are auto-enhanced by Gemma 3 12B for better results — keep your prompt natural and descriptive
- The negative prompt is built-in: blurry, watermark, subtitles, etc. Use `--negative-prompt "extra terms"` to **append** to the defaults, or prefix with `!` to fully override: `--negative-prompt "!only these terms"`.

Notes (video)

- Uses LTX 2.3 with a two-pass pipeline: first pass at half-resolution for structure, then latent upscale + refinement for detail.
- Audio is generated automatically alongside the video (ambient sounds, effects). No separate audio step needed.
- **IMPORTANTE**: Si el usuario envía un audio y pide generar video con él, DEBES incluir `--audio` con la ruta al archivo de audio (ej. `--audio "./media/inbound/file_NNN.ogg"`). Sin `--audio`, el audio del usuario NO se usará y se generará audio ambiente genérico.
- **`--audio`**: optionally provide a local audio file (wav/mp3/ogg/flac/m4a) as a conditioning reference. The model uses it to synchronize video motion to the rhythm, speech, or effects in the audio. The output audio is **regenerated by the model** (not the original file). If the user wants the exact original audio track on the video, replace it afterward with ffmpeg. Can be combined with `--image`.
- Output format is MP4 (auto codec). Compatible with Telegram and most players.
- For image-to-video, `--image` accepts a local path. The script uploads it to the broker automatically.
- `--aspect` and `--resolution` are ignored in i2v mode if the image already defines dimensions (the image is resized to the closest preset).
- Video generation is significantly slower than image generation. A 5s 720p video may take several minutes.
- **CRITICAL**: Always use `exec timeout=1800` for video generation. The default exec timeout (300s) is NOT enough. Example: `exec timeout=1800 uv run {baseDir}/scripts/generate_video.py ...`
- After generation, send the video with the `message` tool: `{ "action": "send", "message": "Aquí va el video", "media": "./output.mp4" }`.
- One video per invocation. Do not batch video requests.

---

# ComfyUI Local — Song Generation (ACE Step 1.5)

Use the bundled script to generate songs locally through the broker on the Windows host.

Before calling the script, always send a short confirmation message to the user with the `message` tool. Example: `Ok, voy a generar una canción de 2 minutos de rock épico. Tardará un poco.`

Generate a song (basic)

```bash
uv run {baseDir}/scripts/generate_song.py --tags "rock, epic, female vocals" --filename "output.mp3"
```

Generate a song with lyrics

```bash
uv run {baseDir}/scripts/generate_song.py --tags "pop, ballad, male vocals" --lyrics "Verse 1\nHere are my lyrics...\n\nChorus\nThis is the chorus..." --filename "output.mp3"
```

Generate with custom BPM, key, and duration

```bash
uv run {baseDir}/scripts/generate_song.py --tags "electronic, ambient" --filename "output.mp3" --duration 240 --bpm 90 --key "A minor" --language en
```

Use a reference audio for style/timbre transfer

```bash
uv run {baseDir}/scripts/generate_song.py --tags "rock, guitar" --reference-audio "./media/inbound/reference.mp3" --filename "output.mp3"
```

Tag guide

- Tags describe the genre, style, instruments, and mood: `rock, epic, guitar solo, cinematic, female vocals`
- Multiple tags separated by commas
- Be specific: `hard rock, electric guitar, power ballad` produces better results than just `rock`
- Include vocal type if relevant: `male vocals`, `female vocals`, `duet`, `choir`

Key options

- Format: `<root> <quality>` — e.g. `C major`, `E minor`, `F# minor`, `Bb major`
- All standard roots supported: C, C#, Db, D, D#, Eb, E, F, F#, Gb, G, G#, Ab, A, A#, Bb, B
- Default: `C major`

Language codes

- `es` (Spanish, default), `en` (English), `ja` (Japanese), `zh` (Chinese), `de` (German), `fr` (French), `pt` (Portuguese), `ru` (Russian), `it` (Italian), `ko` (Korean), and more.

Notes (songs)

- Uses ACE Step 1.5 XL SFT+Turbo merge by default (`--quality xl-merge`, 8 steps, CFG 1.0). Blended SFT weights with turbo speed — less artifacts, fewer wrong notes, better structure. Community reports ~30% perceived improvement over pure turbo.
- `--quality xl-turbo` uses the pure XL Turbo model (8 steps, CFG 1.0). Fast generation with great quality. Use as fallback if merge model causes issues with LoRAs.
- `--quality xl-sft` uses 50 steps with CFG 7.0 and APG (Adaptive Projected Guidance) via the `AceStepSFTGenerate` custom node — best detail & prompt adherence, slower. Use when maximum audio fidelity matters.
- `--quality high` uses the original 2B base turbo model with 4B encoder split (8 steps).
- `--quality standard` uses the AIO checkpoint with the smaller encoder (faster, lower quality). Only use as fallback.
- Output format is MP3 at 320kbps. Compatible with Telegram and all players.
- **Lyrics**: Write lyrics in the language matching `--language`. Cocobot should compose the lyrics creatively and pass them via `--lyrics`.
- **Reference audio**: `--reference-audio` sets the timbre/style from another song. The script uploads it to the broker automatically.
- `--quality standard` uses the AIO checkpoint with the smaller encoder (faster, lower quality). Only use as fallback.
- `--format flac` outputs lossless FLAC instead of the default MP3 (320kbps). Use FLAC when audio fidelity matters (master copies, further processing). Default is `mp3` for compatibility.
- Song generation is fast: a 2-minute song typically takes 30-60 seconds.
- After generation, send the song with the `message` tool: `{ "action": "send", "message": "Aquí va la canción", "media": "./output.mp3" }`.
- Use `--count N` (or `-n N`) to generate multiple variations in a single batch. Files are named `output-1.mp3`, `output-2.mp3`, etc. Each gets a different seed automatically.
- **Always use `--count N`** instead of calling the script multiple times — this keeps all requests in the same broker batch and avoids repeated model loading/unloading.

### Edit mode (inpainting a section of a song)

Re-render a specific time range of an existing song (fix vocal quality, change instrumentation, etc.). The rest of the song remains untouched.

Edit a section (fix vocal clarity):

```bash
uv run {baseDir}/scripts/generate_song.py --edit "./original.mp3" --start 45 --end 50 --tags "rock, epic, female vocals" --lyrics "Same lyrics as original..." --filename "./edited.mp3"
```

Edit with stronger denoise (change melody/feel):

```bash
uv run {baseDir}/scripts/generate_song.py --edit "./original.mp3" --start 30 --end 50 --tags "pop, ballad" --lyrics "Same lyrics as original..." --filename "./edited.mp3" --denoise 0.5
```

Edit-specific flags:

| Flag          | Default | Description |
|---------------|---------|-------------|
| `--edit`      | —       | Path to original MP3 (activates edit mode) |
| `--start`     | —       | Start of edit region in seconds (required) |
| `--end`       | —       | End of edit region in seconds (required) |
| `--denoise`   | 0.25    | Regeneration strength (0.05 = subtle, 1.0 = full) |
| `--crossfade` | 0.5     | Crossfade at edit boundaries in seconds |

How it works: the script VAE-encodes the original, runs KSampler with partial denoise on the full latent (preserving structure), then uses ffmpeg to splice only the edit region back into the original with smooth crossfade.

Denoise guide:

| Range       | Use case |
|-------------|----------|
| 0.15 – 0.30 | Fix vocal clarity, clean small artifacts. Preserves temporal structure and lyrics placement. |
| 0.30 – 0.50 | Moderate change: adjust timbre, slight melodic variation. |
| 0.50 – 0.80 | Heavy change: new melody/instrumentation. Lyrics may shift position. |

Notes (edit mode):

- **MUST pass the same `--tags`, `--lyrics`, `--bpm`, `--key`** as the original song — without matching conditioning the edit will sound incoherent.
- **Always include `--lyrics`** even for small edits — without lyrics conditioning the model may generate instrumental-only content in the edit region.
- Duration is auto-detected from the original file (no `--duration` needed).
- `--count` is not supported in edit mode (one edit per invocation).
---

## Sound Effects (SFX) Generation

Model: **Stable Audio Open 1.0** (stabilityai/stable-audio-open-1.0) — 1.2B params, 44.1 kHz stereo output.
VRAM: ~4 GB (FP16). Max duration: ~47 seconds.
Auto-downloads on first run (~5 GB from HuggingFace).

### Direct (WSL, with GPU)

```bash
uv run {baseDir}/scripts/generate_sfx.py --prompt "cat hissing aggressively" --filename ./sfx.wav
uv run {baseDir}/scripts/generate_sfx.py --prompt "thunder rolling in the distance" --duration 10 --filename ./thunder.wav
uv run {baseDir}/scripts/generate_sfx.py --prompt "glass shattering" --count 3 --filename ./glass.wav
```

### Via Broker (from sandbox container)

```bash
python3 {baseDir}/scripts/generate_sfx_broker.py --prompt "rain on a tin roof" --filename /workspace/temp/rain.wav
```

### Options

| Flag                | Default                          | Description |
|---------------------|----------------------------------|-------------|
| `--prompt`          | (required)                       | Text description of the sound effect |
| `--filename`        | (required)                       | Output WAV path |
| `--duration`        | 10.0                             | Duration in seconds (max ~47) |
| `--steps`           | 100                              | Diffusion steps |
| `--guidance`        | 7.0                              | CFG scale |
| `--count`           | 1                                | Number of variations (different seeds) |
| `--negative-prompt` | "Low quality, distorted, noise." | What to avoid |

### Notes

- Output is always 44.1 kHz stereo 16-bit WAV (high quality).
- HuggingFace token required (gated model). Auto-read from `~/.cache/huggingface/token`.
- Multiple prompts + filenames supported: `--prompt "A" "B" --filename a.wav b.wav`
- Broker wrapper uses gpu-exec endpoint (stops llama → runs SFX → restarts llama).

---

## Text-to-Speech (TTS)

Model: **Qwen3-TTS** (1.7B default, 0.6B with `--fast`). Multilingual (Spanish, English, Chinese, etc.).
VRAM: ~6 GB (FP16). Falls back to CPU when insufficient VRAM.

### Via Broker (from sandbox container — preferred)

```bash
python3 {baseDir}/scripts/generate_speech_broker.py --text "¡Miau! Hola Raúl" --filename /workspace/temp/cocobot.wav
python3 {baseDir}/scripts/generate_speech_broker.py --text "Hello world" --ref-audio /workspace/skills/comfyui-local/scripts/assets/ref.wav --ref-text "transcript" --filename /workspace/temp/clone.wav
```

### Direct (WSL, with GPU)

```bash
uv run {baseDir}/scripts/generate_speech.py --text "Hello" --filename ./speech.wav
uv run {baseDir}/scripts/generate_speech.py --text "Hola" --ref-audio ./ref.wav --ref-text "Reference transcript" --filename ./clone.wav
uv run {baseDir}/scripts/generate_speech.py --text "Hi there" --speaker Mochi --instruct "Speak playfully" --filename ./mochi.wav
```

### Modes

1. **Voice clone** (default for Cocobot): `--ref-audio` + `--ref-text` — clones the voice from a reference sample.
2. **Preset speaker**: `--speaker Mochi` + `--instruct "Speak playfully"` — uses built-in voices.
3. **Voice design**: `--design "A warm female voice with a slight accent"` — creates a new character voice from a natural-language description.

### Options

| Flag            | Default | Description |
|-----------------|---------|-------------|
| `--text`        | (required) | Text to synthesize |
| `--filename`    | (required) | Output WAV path |
| `--language`    | auto    | Language override (Spanish/English/Chinese/...) |
| `--fast`        | off     | Use 0.6B model (~3x faster, lower quality) |
| `--ref-audio`   | —       | Reference audio for voice cloning |
| `--ref-text`    | —       | Transcript of the reference audio |
| `--speaker`     | —       | Preset speaker name (Vivian/Mochi/Ryan/...) |
| `--instruct`    | —       | Voice style instruction |
| `--design`      | —       | Natural-language voice description |
| `--max-duration` | 300    | Max output duration in seconds |

### Notes (TTS)

- **CRITICAL: ALWAYS use `generate_speech_broker.py` for TTS.** This is the ONLY correct way to generate speech from the sandbox. It handles the broker gpu-exec swap automatically (stops llama-server → runs TTS on GPU → restarts llama-server). NEVER try to call llama-server's API directly for TTS — llama-server runs the Qwen3.5-27B chat model, NOT a TTS model.
- **NEVER write your own TTS script or try alternative approaches.** The infrastructure is already built and tested. Just call `generate_speech_broker.py` with the right arguments.
- For long texts, split into fragments and call `generate_speech_broker.py` once per fragment. Each call goes through the broker (stop llama → TTS → restart llama), so minimize the number of fragments.
- The `--timeout` flag controls how long the broker waits for the TTS to finish. Default is 900s (15 min). For very long texts, increase it.
- First run may be slow: the TTS model (~3.4 GB) downloads from HuggingFace on first use. Subsequent runs use the cached model.
- Output is always WAV (24 kHz mono). Convert to other formats with ffmpeg if needed.
- English, Spanish, Chinese, and other languages are all supported. Use `--language English` to force English if auto-detection fails.
- If no `--ref-audio` and no `--speaker` and no `--design` are given, the script uses the default Cocobot voice (from `assets/cocobot-voice-ref.wav`).
- Use `exec timeout=900` when calling from sandbox to match the broker timeout.
