---
description: Snapshot estructurado del estado de trabajo.
agent: maker
---

Escribe o actualiza un checkpoint bajo el directorio de tarea activo, en la bitácora:

```
$BITACORA_DIR/proyectos/<repo>/tareas/AAAA-MM-DD-<slug>/checkpoint.md
```

`$BITACORA_DIR` vale por defecto `~/Documents/GitHub/bitacora`. Si no hay tarea
activa, usa `.../tareas/AAAA-MM-DD-sesion/checkpoint.md`.
**No crees nunca `CHECKPOINT.md` en la raíz del proyecto** — va contra la política
de artefactos del repo.

El checkpoint debe incluir:

- **Fecha y rama**.
- **Hecho en esta sesión**: lista concreta de cambios.
- **Pendiente**: qué queda y dónde está cada pieza.
- **Decisiones tomadas**: con justificación breve.
- **Próximos pasos**: qué hacer al retomar.

Alternativamente, si la sesión va a continuar en otro agente, delega en la skill
`handoff` en lugar de escribir el checkpoint manualmente.

Cuando escribas en español, aplica `anti-ai-style` y `castellano-peninsular`. Sin
relleno.
