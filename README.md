# Cocobot - Agente OpenClaw + llama.cpp

Agente de IA **Cocobot** basado en [OpenClaw](https://openclaw.org), integrado con WhatsApp y ejecutando modelos locales vía llama.cpp.

## 📁 Estructura

```
Openclaw/
├── start-openclaw.ps1          # Script de inicio (Docker + llama-server + Whisper + Gateway)
├── models.ini                  # Config del router llama-server (contexto, offloading, etc.)
├── whisper-server.py           # Servidor de transcripción de voz local
├── openclaw.json.template      # Plantilla de configuración (sin credenciales)
├── agent_sandbox_linked/       # Personalidad y reglas del agente
│   ├── SOUL.md                 # Personalidad y tono
│   ├── IDENTITY.md             # Identidad y rol
│   ├── AGENTS.md               # Reglas anti-bucles
│   ├── USER.md                 # Info del usuario
│   └── ...
├── llama-cpp/                  # Binarios llama-server (gitignored, ~150 MB)
│   ├── llama-server.exe
│   ├── ggml-cuda.dll
│   └── ...
└── models/                     # GGUFs (gitignored, ~63 GB)
    ├── qwen3-coder-next/       # 80B MoE Q4_K_M (45 GB)
    └── qwen3-vl-30b/           # 30B VL Q4_K_M (17.3 GB) + mmproj (679 MB)
```

## 🧠 Modelos

Inferencia local vía **llama.cpp** en modo router (swap automático, un modelo a la vez).

| Modelo | Params | Quant | Contexto | VRAM | Velocidad | Uso |
|--------|--------|-------|----------|------|-----------|-----|
| Qwen3-Coder-Next | 80B MoE (10/512 activos) | Q4_K_M | 256k | 31 GB | ~30-39 tok/s | Texto, código |
| Qwen3-VL-30B-A3B | 30B MoE (8/128 activos) | Q4_K_M | 110k | 30 GB | ~183 tok/s | Imágenes |

### Offloading híbrido (Coder)

El modelo de 80B no cabe entero en GPU con contexto grande. Solución: **offloading parcial de expertos MoE** vía `-ot`:

- **Capas 0-25** (26 capas): expertos MoE en CPU/RAM
- **Capas 26-47** (22 capas): expertos MoE en GPU
- Atención, DeltaNet, embeddings: siempre en GPU

Resultado: **+107%** sobre Ollama baseline (14 → 30+ tok/s).

### Swap de modelos

El router (`--models-max 1`) mantiene un solo modelo en VRAM. Al recibir un request para otro modelo, descarga el actual y carga el nuevo (~7-25s según modelo).

## 🖥️ Hardware Requerido

- **GPU**: RTX 5090 32 GB (o equivalente con ≥32 GB VRAM)
- **CPU**: AMD 7800X3D o similar (para expertos MoE en CPU)
- **RAM**: 64 GB DDR5 (para offloading de expertos)
- **Disco**: NVMe con ~70 GB libres para modelos

## 🚀 Instalación

### 1. Instalar dependencias

```powershell
npm install -g openclaw         # Gateway
# Docker Desktop                # Para sandbox del agente
```

### 2. Descargar binarios y modelos

```powershell
# llama.cpp (build 7938+, con soporte CUDA y -ot)
# Descargar de: https://github.com/ggml-org/llama.cpp/releases
# Extraer en: llama-cpp/

# Modelos GGUF
# Qwen3-Coder-Next Q4_K_M → models/qwen3-coder-next/
# Qwen3-VL-30B-A3B Q4_K_M + mmproj → models/qwen3-vl-30b/
```

### 3. Configurar openclaw.json

Copia `openclaw.json.template` a `C:\Users\TuUsuario\.openclaw\openclaw.json` y rellena:

- `gateway.auth.token` — Token de autenticación del gateway
- `agents.defaults.sandbox.docker.env.*` — API keys (Gemini, FAL, GitHub, HA)
- `tools.web.search.apiKey` — API key de Brave Search
- `channels.whatsapp.allowFrom` — Número de teléfono autorizado

### 4. Iniciar

```powershell
.\start-openclaw.ps1
```

El script arranca en orden: Docker → llama-server router → Whisper → OpenClaw Gateway.  
Al hacer **Ctrl+C**, para todo (incluyendo llama-server, liberando VRAM).

### 5. Conectar WhatsApp

```powershell
npx openclaw channels whatsapp link
```

## ⚙️ Configuración

### WhatsApp
- **DM**: Solo números en `allowFrom`
- **Grupos**: Requiere mención ("Cocobot")
- **ACK**: 👀 en menciones de grupo
- **Prefijo**: `[Cocobot]`

### models.ini

Configuración del router llama-server. Cada sección `[nombre]` corresponde a un subdirectorio en `models/` con el GGUF. Parámetros clave:

```ini
[qwen3-coder-next]
ctx-size = 262144          # 256k tokens
ngl = 99                   # Todas las capas a GPU
flash-attn = on
no-mmap = true
ctk = f16                  # KV cache en f16
ctv = f16
fit = off                  # Desactivar auto-fit (no entiende -ot)
ot = blk.0.ffn_gate_exps=CPU,...  # Expertos capas 0-25 a CPU

[qwen3-vl-30b]
ctx-size = 112640          # ~110k tokens
ngl = 99                   # Todo en GPU (cabe entero)
flash-attn = on
```

## 🔧 Solución de Problemas

### UTF-8 en Windows
Si ves `EPERM: operation not permitted, mkdir 'C:\Users\RaÃºl'`:
```powershell
[System.IO.File]::WriteAllText($path, $content, [System.Text.Encoding]::UTF8)
```

### Bucles del agente
1. Parar gateway: `npx openclaw gateway stop`
2. Borrar sesiones: `C:\Users\TuUsuario\.openclaw\agents\main\sessions\*.jsonl`
3. Reiniciar

### llama-server no arranca
- Verificar que `llama-cpp/llama-server.exe` existe
- Verificar GGUFs en `models/qwen3-coder-next/` y `models/qwen3-vl-30b/`
- Puerto 8086 libre: `netstat -an | findstr 8086`

## 📝 Notas

- **NO** subir credenciales (`openclaw.json` real, API keys)
- **NO** subir modelos ni binarios (gitignored, ~63 GB)
- **NO** subir sesiones (`.jsonl`)
- Los Modelfile.* son legacy de Ollama, ya no se usan

## 📅 Historial

- **2026-02-15**: Migración a llama.cpp router con swap de modelos (Qwen3-Coder-Next 80B + Qwen3-VL-30B)
- **2026-02-14**: Offloading híbrido MoE vía `-ot`, +107% sobre Ollama (14 → 30+ tok/s)
- **2026-02-13**: Descarga de Qwen3-Coder-Next Q4_K_M y Qwen3-VL-30B-A3B
- **2026-02-09**: Configuración inicial con anti-bucles y fixes UTF-8
