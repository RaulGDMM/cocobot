# Cocobot - Agente IA con alma de gato 🐱🤖

Agente de IA **Cocobot** basado en [Hermes Agent](https://github.com/nousresearch/hermes), integrado con WhatsApp y ejecutando modelos locales vía llama.cpp.

## 📁 Estructura

```
Openclaw/
├── start-hermes-wsl.sh           # Script de inicio (Docker + llama-server + Whisper + Hermes)
├── models.ini                    # Config del router llama-server (contexto, offloading, etc.)
├── whisper-server.py             # Servidor de transcripción de voz local
├── hermes.yaml.template          # Plantilla de configuración (sin credenciales)
├── agent_sandbox_linked/         # Personalidad y reglas del agente
│   ├── SOUL.md                   # Personalidad y tono
│   ├── IDENTITY.md               # Identidad y rol
│   ├── AGENTS.md                 # Reglas anti-bucles
│   ├── USER.md                   # Info del usuario
│   └── ...
├── llama-cpp/                    # Binarios llama-server (gitignored, ~150 MB)
│   ├── llama-server.exe
│   ├── ggml-cuda.dll
│   └── ...
└── models/                       # GGUFs (gitignored, ~63 GB)
    └── qwen3.6-27b-bartowski-q6_k_l/  # Modelo actual
```

## 🧠 Modelos

Inferencia local vía **llama.cpp** en modo router.

| Modelo | Params | Quant | Contexto | VRAM | Velocidad | Uso |
|--------|--------|-------|----------|------|-----------|-----|
| Qwen3.6-27B Bartowski | 27B | Q6_K_L | 115K | ~28 GB | ~100 tok/s | Texto, código, orquestación |

### Offloading híbrido

El modelo cabe entero en GPU con contexto de 115K tokens. Configuración:

- **Capas**: Todas en GPU
- **KV Cache**: K Q8_0 / V Q5_1
- **Flash Attention**: Activado
- **MTP + ngram**: Activado para speculative decoding

## 🖥️ Hardware Requerido

- **GPU**: RTX 5090 32 GB (o equivalente con ≥32 GB VRAM)
- **CPU**: AMD 7800X3D o similar
- **RAM**: 64 GB DDR5
- **Disco**: NVMe con ~70 GB libres para modelos

## 🚀 Instalación

### 1. Instalar dependencias

```bash
pip install hermes-agent         # Hermes Agent
# Docker Desktop                # Para sandbox del agente
```

### 2. Descargar binarios y modelos

```bash
# llama.cpp (build 10170+, con soporte CUDA)
# Descargar de: https://github.com/ggml-org/llama.cpp/releases
# Extraer en: llama-cpp/

# Modelo GGUF
# Qwen3.6-27B Bartowski Q6_K_L → models/qwen3.6-27b-bartowski-q6_k_l/
```

### 3. Configurar hermes.yaml

Copia `hermes.yaml.template` a `~/.hermes/config.yaml` y rellena:

- `providers.custom.llama-server` — Endpoint del servidor llama.cpp
- `gateway.auth.token` — Token de autenticación
- `channels.whatsapp.allowFrom` — Número de teléfono autorizado

### 4. Iniciar

```bash
./start-hermes-wsl.sh
```

El script arranca en orden: Docker → llama-server → Whisper → Hermes Gateway.  
Al hacer **Ctrl+C**, para todo (incluyendo llama-server, liberando VRAM).

### 5. Conectar WhatsApp

```bash
hermes channels whatsapp link
```

## ⚙️ Configuración

### WhatsApp
- **DM**: Solo números en `allowFrom`
- **Grupos**: Requiere mención ("Cocobot")
- **ACK**: 👀 en menciones de grupo
- **Prefijo**: `[Cocobot]`

### models.ini

Configuración del router llama-server. Cada sección `[nombre]` corresponde a un subdirectorio en `models/` con el GGUF.

```ini
[qwen3.6-27b-bartowski-q6_k_l]
ctx-size = 117964          # 115K tokens
ngl = 99                   # Todas las capas a GPU
flash-attn = on
no-mmap = true
ctk = q8_0                 # KV cache K en Q8_0
ctv = q5_1                 # KV cache V en Q5_1
spec-type = draft-mtp,ngram-simple  # Speculative decoding
ubatch-size = 2048         # Ultra-batch para prompt processing
```

## 🔧 Solución de Problemas

### UTF-8 en Windows
Si ves `EPERM: operation not permitted, mkdir 'C:\Users\RaÃºl'`:
```powershell
[System.IO.File]::WriteAllText($path, $content, [System.Text.Encoding]::UTF8)
```

### Bucles del agente
1. Parar gateway: `hermes gateway stop`
2. Borrar sesiones: `~/.hermes/sessions/*.jsonl`
3. Reiniciar

### llama-server no arranca
- Verificar que `llama-cpp/llama-server.exe` existe
- Verificar GGUF en `models/qwen3.6-27b-bartowski-q6_k_l/`
- Puerto 8086 libre: `netstat -an | findstr 8086`

## 📝 Notas

- **NO** subir credenciales (`hermes.yaml` real, API keys)
- **NO** subir modelos ni binarios (gitignored, ~63 GB)
- **NO** subir sesiones (`.jsonl`)
- Los Modelfile.* son legacy de Ollama, ya no se usan

## 📅 Historial

- **2026-08**: Migración a Hermes Agent + Qwen3.6-27B Bartowski Q6_K_L (115K ctx)
- **2026-02-15**: Migración a llama.cpp router con swap de modelos (Qwen3-Coder-Next 80B + Qwen3-VL-30B)
- **2026-02-14**: Offloading híbrido MoE vía `-ot`, +107% sobre Ollama (14 → 30+ tok/s)
- **2026-02-13**: Descarga de Qwen3-Coder-Next Q4_K_M y Qwen3-VL-30B-A3B
- **2026-02-09**: Configuración inicial con anti-bucles y fixes UTF-8
