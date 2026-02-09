# Cocobot Workspace

Bienvenido al workspace de Cocobot. Este directorio contiene todos los archivos generados durante el uso de la IA assistant.

## 📁 Estructura de Archivos

### Archivos de Configuración (Raíz)
- **AGENTS.md** - Reglas de comportamiento y protocolos de comunicación
- **SOUL.md** - Persona y tono de Cocobot
- **USER.md** - Datos del usuario (Raúl)
- **IDENTITY.md** - Identidad de Cocobot
- **TOOLS.md** - Documentación de herramientas y comandos
- **HEARTBEAT.md** - Configuración de heartbeat (vacío por defecto)

### Directorios Organizados

#### 📁 /html
Páginas web generadas:
- Comparaciones políticas (Trump, Vox, etc.)
- Páginas sobre gatos
- Juegos interactivos
- Series y películas
- Predicciones de vivienda

#### 📁 /imagenes
Imágenes generadas y recibidas:
- Archivos principales en raíz
- Directorios organizados: generadas/ y recibidas/

#### 📁 /scripts
Scripts Python:
- Análisis de imágenes
- Generación de imágenes
- Despliegue en GitHub Pages
- Sistema de cron
- Reporteros de tareas

#### 📁 /notas
Documentación y notas:
- Datos técnicos del usuario
- Estructura de archivos
- Índices de directorios

#### 📁 /audio, /videos
Archivos multimedia recibidos

#### 📁 /docs, /memory
Documentación y registros de memoria

## 🚀 Comandos Útiles

### Publicar página web en GitHub Pages
```bash
python3 /workspace/gh_pages_deploy.py /workspace/html/tu-archivo.html --name "nombre-pagina"
```

### Generar imagen con IA
```bash
python3 /workspace/scripts/generar-imagen-raul.py
```

### Organizar archivos
```bash
python3 /workspace/scripts/organizar_auto.py
```

## 📝 Notas

- Todos los archivos están organizados por tipo
- Consulta `/notas/` para documentación detallada
- La configuración de Cocobot se mantiene en archivos de texto para persistencia

---

*Workspace organizado por Cocobot*
*Fecha: 8 de febrero de 2026*