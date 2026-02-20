# Monitorización de Actualizaciones - Qwen3-Coder-Next y Alibaba Qwen Image

Última verificación: 19 febrero 2026
Estado actual: llama.cpp actualizado (PR #19375 implementado)
Rendimiento actual: ~49 t/s

## 🔔 Notificaciones Pendientes

### Actualizaciones Relevantes a Monitorear:

#### 1. **llama.cpp PRs futuros**
   - Buscar mejoras en compute graph para Qwen3 Next
   - Optimizaciones CUDA/Vulkan específicas
   - Mejoras en KV-cache management

#### 2. **Qwen3-Coder-Next versiones**
   - Qwen3.5-Coder-Next (si sale)
   - Mejoras en MoE routing
   - Nuevos quantizations MXFP4 mejorados

#### 3. **vLLM improvements**
   - PagedAttention optimizations
   - Better batching para MoE models
   - Soporte nativo Blackwell RTX 5090

#### 4. **GGUF format updates**
   - Nuevo formato con mejor compresión
   - Soporte para nuevos tipos de cuantización
   - Optimizaciones para RTX 50 series

#### 5. **Google Gemma open source**
   - Rumores sobre "Gemma 4" (codename interno)
   - Google DeepMind developer hints release coming soon
   - Estimación: Q1-Q2 2026 según manifold.markets
   - Última versión real: Gemma 3 (agosto 2025)

#### 6. **Alibaba Qwen Image (multimodal)**
   - 🎯 Prioridad alta: Qwen Image 2.0 ya lanzado (feb 10, 2026)
   - Buscar actualizaciones de Qwen Image 2.0
   - Modelos alternativos que igualen/superen capacidades:
     * Generación de imágenes de alta calidad (hasta 2K native)
     * Edición multimodal (imagen + texto)
     * Renderizado profesional de texto

#### 7. **Wan AI video models open source**
   - Monitorizar cuando salgan pesos de Wan 2.5/2.6 open-source
   - Models that equal/superate current setup (Qwen3-Coder-Next + RTX 5090)

#### 8. **CUALQUIER MODELO QUE MEJORE TU SETUP ACTUAL:**
   - **LLMs**: Que superen Qwen3-Coder-Next en SWE-Bench + velocidad local
   - **Video**: Que superen LTX-2 en calidad/speed con RTX 5090
   - **Image**: Que superen Qwen Image 2.0 en calidad/speed con RTX 5090

## 📊 Benchmarks Relevante

| Modelo | SWE-Bench Verified | T/S (RTX 5090) | Multimodal |
|--------|-------------------|---------------|------------|
| Qwen3-Coder-Next | 70.6% | ~49 t/s actual | ❌ Texto solo |
| Qwen Image 2.0 | - | - | ✅ Imagen+Texto |

## 🔍 Palabras Clave para Búsqueda Futura

### Coding & Inference:
- "llama.cpp qwen3-coder-next speedup"
- "qwen3-coder-next performance February 2026"
- "RTX 5090 qwen3-coder-next benchmark"
- "MXFP4 qwen3-coder-next optimization"
- "gemma 4 release roadmap"
- "google gemini 3.5 snow bunny"

### Multimodal (Qwen Image):
- "qwen image 2.0 update February 2026"
- "qwen image alternative open source model"
- "Qwen Image weights Hugging Face"
- "alibaba qwen image 2.0 features"
- "text to image generation open source February 2026"

### Video Models (Wan/LTX):
- "wan 2.5 open source weights February 2026"
- "wan 2.6 release status weights download"
- "open source video generation RTX 5090"
- "LTX-2 improvement local inference"

---

*Nota: Actualizar cada semana o cuando haya noticias de mejoras significativas (>10%)*