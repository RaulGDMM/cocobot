# Cocobot - Configuración del Agente OpenClaw

Este repositorio contiene la configuración esencial de **Cocobot**, un agente de IA basado en OpenClaw integrado con WhatsApp.

## 📁 Estructura del Repositorio

```
cocobot/
├── agent_sandbox_linked/        # Configuración del agente
│   ├── AGENTS.md               # Reglas de comportamiento y anti-bucles
│   ├── SOUL.md                 # Personalidad y tono del agente
│   ├── IDENTITY.md             # Identidad y rol del agente
│   ├── USER.md                 # Información del usuario
│   ├── TOOLS.md                # Herramientas disponibles
│   ├── BOOTSTRAP.md            # Inicialización del agente
│   └── HEARTBEAT.md            # Monitoreo de estado
├── openclaw.json.template      # Configuración del gateway (PLANTILLA)
├── Modelfile.*                 # Configuraciones de modelos Ollama
├── start-openclaw.ps1          # Script de inicio automático
└── README.md                   # Este archivo
```

## 🚀 Restauración desde Cero

### 1. Instalar OpenClaw
```powershell
npm install -g openclaw
```

### 2. Configurar openclaw.json
- Copia `openclaw.json.template` a `C:\Users\TuUsuario\.openclaw\openclaw.json`
- **IMPORTANTE**: Reemplaza los siguientes valores sensibles:
  - `gateway.auth.token` - Genera uno nuevo o usa el que tengas
  - `agents.defaults.sandbox.docker.env.GEMINI_API_KEY` - Tu API key de Gemini
  - `agents.defaults.sandbox.docker.env.FAL_KEY` - Tu API key de FAL
  - `agents.defaults.sandbox.docker.env.OPENCLAW_TOKEN` - Mismo que gateway.auth.token
  - `agents.defaults.sandbox.docker.env.GH_PAGES_TOKEN` - Tu token de GitHub
  - `agents.defaults.sandbox.docker.env.HA_TOKEN` - Tu token de Home Assistant
  - `tools.web.search.apiKey` - Tu API key de Brave Search
  - `skills.entries.nano-banana-pro.apiKey` - Tu API key de Gemini
  - `skills.entries.veo-video.env.FAL_KEY` - Tu API key de FAL
  - `channels.whatsapp.allowFrom` - Tu número de teléfono

### 3. Configurar el Workspace del Agente
- Copia la carpeta `agent_sandbox_linked/` a tu ubicación preferida (ej: `E:\Workspace\Openclaw\`)
- OpenClaw buscará automáticamente los archivos de configuración

### 4. Configurar Modelos Ollama
```powershell
# Crear los modelos optimizados
ollama create glm-4.7-flash-optimized -f Modelfile.glm-optimized
```

### 5. Iniciar el Gateway
```powershell
# Opción 1: Script automático
.\start-openclaw.ps1

# Opción 2: Manual
npx openclaw gateway --port 18789 --verbose
```

### 6. Conectar WhatsApp
```powershell
npx openclaw channels whatsapp link
```
Escanea el código QR con WhatsApp.

## ⚙️ Configuración Clave

### WhatsApp
- **Política de DM**: Solo acepta mensajes de números en `allowFrom`
- **Política de Grupos**: Abierta, pero requiere mención ("Cocobot" o número de teléfono)
- **Reacción de ACK**: 👀 en menciones de grupo
- **Prefijo de respuesta**: `[Cocobot]`

### Modelo de IA
- **Modelo**: GLM 4.7 Flash Optimized (via Ollama)
- **Context Window**: 109,568 tokens
- **Max Tokens**: 8,192

### Anti-Bucles Infinitos
El archivo `AGENTS.md` contiene reglas específicas para evitar bucles:
- Máximo 2 reintentos por herramienta fallida
- Nunca reintentar con parámetros idénticos
- Informar al usuario tras fallos persistentes

## 🔧 Solución de Problemas

### UTF-8 Encoding en Windows
Si ves errores `EPERM: operation not permitted, mkdir 'C:\Users\RaÃºl'`:
- PowerShell puede corromper UTF-8 al manipular JSON
- Usa `[System.IO.File]::WriteAllText($path, $content, [System.Text.Encoding]::UTF8)`

### Bucles Infinitos en Envíos
Si el agente se atasca enviando al mismo destino:
1. Para el gateway: `npx openclaw gateway stop`
2. Borra sesiones contaminadas: `C:\Users\TuUsuario\.openclaw\agents\main\sessions\*.jsonl`
3. Reinicia el gateway

### Grupos de WhatsApp con JID Incorrecto
- Los JIDs de grupo pueden cambiar tras migraciones de WhatsApp
- Usa `npx openclaw directory groups list --channel whatsapp` para ver grupos actuales
- Prueba envíos manuales: `npx openclaw message send --target "JID@g.us" --message "test" --channel whatsapp`

## 📝 Notas Importantes

- **NO** subir credenciales al repositorio
- **NO** subir sesiones (`.jsonl`, `sessions.json`)
- **NO** subir archivos generados (imágenes, videos, etc.)
- Revisar `.gitignore` antes de cada commit

## 🔗 Enlaces Útiles

- [OpenClaw Documentation](https://openclaw.org)
- [Repositorio GitHub](https://github.com/RaulGDMM/cocobot)

## 📅 Historial

- **2026-02-09**: Configuración inicial con anti-bucles y fixes UTF-8
