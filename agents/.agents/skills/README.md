# Agent skills

Fuente de verdad de las skills personales:

```text
agents/.agents/skills/
```

Cada skill vive en `agents/.agents/skills/<skill-name>/SKILL.md` y debe tener frontmatter con `name` y `description`. La descripción es importante: los agentes la usan para decidir cuándo cargar la skill.

## Invocación: de proceso o de conocimiento

Las skills de proceso (`idea-refine`, `grilling`, `grill-me`, `spec-driven-development`, `planning-and-task-breakdown`, `incremental-implementation`, `test-driven-development`, `code-review-and-quality`, `code-simplification`, `git-workflow-and-versioning`, `documentation-and-adrs`, `domain-modeling`, `debugging-and-error-recovery`, `source-driven-development`, `api-and-interface-design`, `wait-for-user`) llevan `disable-model-invocation: true` en el frontmatter: las invoca la persona (`/nombre`) y el modelo no las carga solo. Las de conocimiento (`castellano-peninsular`, `anti-ai-style`, `plan-documento`, `redaccion-explicativa`, `doc-review`, `flow-artifacts`, `handoff`, `tool-error-recovery`, `security-and-hardening`) siguen siendo invocables por el modelo. Motivo: el A/B/C del arnés (ADR 0005) midió que cargar el flujo de proceso por defecto duplica el coste sin mejorar los resultados.

Un subagente no puede cargar una skill con `disable-model-invocation`; por eso `review` lleva los criterios esenciales en su propio fichero.

## Criterio de adaptación

Estas skills están adaptadas para trabajo diario con agentes en distintos repositorios. No son una copia literal de ningún pack externo.

Al incorporar o actualizar una skill:

- conserva procesos, límites operativos, señales de alerta y verificación;
- elimina ejemplos demasiado ligados a una pila concreta si no aportan comportamiento;
- adapta ejemplos para que sirvan en código, scripts, CLIs, documentación y configuración;
- evita duplicar reglas que ya cubre otra skill;
- ajusta el `description` para que se active solo cuando aporte valor;
- prefiere texto corto y accionable frente a explicaciones largas.

## Core pack diario

Estas skills forman el conjunto base de ingeniería:

| Skill | Cuándo usarla |
|---|---|
| `idea-refine` | Para convertir una idea vaga en opciones, criterios y siguiente paso. |
| `spec-driven-development` | Para definir requisitos antes de cambios no triviales. |
| `planning-and-task-breakdown` | Para partir una spec o tarea grande en unidades verificables. |
| `source-driven-development` | Para decisiones que dependen de documentación o versiones actuales. |
| `api-and-interface-design` | Para contratos, CLIs, APIs, módulos, formatos y límites entre componentes. |
| `incremental-implementation` | Para implementar en slices pequeñas y verificables. |
| `test-driven-development` | Para lógica, bugs o cambios de comportamiento que deben probarse. |
| `debugging-and-error-recovery` | Para fallos de tests, build, ejecución o comportamiento inesperado. |
| `tool-error-recovery` | Para decidir si un fallo de herramienta puede reintentarse y cómo conservar el error. |
| `code-review-and-quality` | Para revisar cambios antes de darlos por buenos. |
| `code-simplification` | Para simplificar código que funciona pero es más complejo de lo necesario. |
| `security-and-hardening` | Para secretos, inputs externos, permisos, dependencias, logs o datos sensibles. |
| `git-workflow-and-versioning` | Para commits, ramas, staging, conflictos y organización de cambios. |
| `documentation-and-adrs` | Para registrar decisiones, interfaces, reglas de proyecto y contexto duradero. |
| `wait-for-user` | Para parar una tarea hasta que una persona dé una decisión cerrada. En OpenCode usa `question`; en subagentes y otros agentes emite `WAIT_FOR_USER: <decisión concreta>` y se detiene. |

## Skills locales adicionales

Estas skills se mantienen como parte del setup personal, aunque no forman parte del core pack de ingeniería:

| Skill | Cuándo usarla |
|---|---|
| `anti-ai-style` | Para revisar o redactar textos evitando estilo genérico de IA. |
| `plan-documento` | Para planificar un documento largo antes de redactarlo: lector, arco, mapa de conceptos y una ficha por apartado, en una plantilla que luego se rellena. |
| `redaccion-explicativa` | Para redactar textos que lleven al lector en lugar de comprimir el significado: orden explicativo, ideas difíciles desarrolladas, enlaces explícitos, transiciones y resúmenes. |
| `castellano-peninsular` | Para textos en español peninsular formal: documentos, informes, texto de interfaz y diapositivas, con un fichero propio para calcos y números, interfaz y presentaciones. |
| `doc-review` | Para leer los comentarios anclados por línea que deja mesh-review en `.ai/review/` (esquema en `doc-review/schema.json`), actuar sobre el documento por tipo y prioridad, y cerrar la revisión marcando cada comentario como resuelto. Va emparejada con la extensión mesh-review de VS Code y el cliente de Neovim. |
| `dotmesh-design` | Para generar interfaces y assets con el sistema de diseño dotmesh (Paper · Ink · Syntax). Solo a petición: se invoca con `/dotmesh-design` y no se auto-aplica (`disable-model-invocation`). `docs/DESIGN.md` sigue siendo la fuente de verdad. |
| `flow-artifacts` | Para las fases en las que la persona tiene que leer mucho o decidir varias cosas a la vez (interrogar un plan con tres o más preguntas cerradas e independientes, revisar una spec larga, informar de resultados medidos, seguir una tanda larga): publica una página de artifact en claude.ai con la paleta dotmesh, que abre con un resumen y pliega el detalle. La persona la afina con comentarios anclados que envía a Claude y contesta lo cerrado con un clic. Se decide en cada fase. Solo Claude Code, porque necesita la herramienta Artifact; se carga junto a `artifact-design`. |

## Interrogatorio, dominio y traspaso

Adaptadas de [mattpocock/skills](https://github.com/mattpocock/skills) (MIT). Complementan la exploración divergente ahora integrada en `grilling`, `idea-refine` (el antiguo agente `debate`).

| Skill | Cuándo usarla |
|---|---|
| `grilling` | Para interrogar un plan o diseño hasta resolver cada rama del árbol de decisiones. Si el plan fija terminología o toma decisiones difíciles de revertir, actualiza el glosario (`CONTEXT.md`) y propone ADR sobre la marcha. |
| `grill-me` | Disparador de cara al usuario para iniciar una sesión de interrogatorio. |
| `domain-modeling` | Para fijar la terminología del dominio (lenguaje ubicuo) y mantener `CONTEXT.md`. |
| `handoff` | Para compactar la sesión en un traspaso entre OpenCode, Claude Code y Codex, o al pausar con trabajo en curso. |
