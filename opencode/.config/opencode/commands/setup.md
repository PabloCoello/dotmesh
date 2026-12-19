---
description: Inicializa el proyecto para el sistema de agentes.
agent: maker
---

Initialize this workspace for the agent system using the shared skills from `~/.agents/skills/`:

1. If `AGENTS.md` does not exist, run `opencode init` and then review the generated file.
2. Detect project stack: language, framework, build tool, package manager.
3. Confirm the project instructions mention relevant commands, boundaries, verification steps, and that shared skills are available from `~/.agents/skills/`.
4. **Pin the project language.** The global `~/.config/opencode/AGENTS.md` defaults user-facing prose to peninsular Spanish for the whole machine. Determine this project's prose language — match the existing docs; if the repo is clearly English (or has no Spanish prose), treat it as English — and write an explicit line in the local `AGENTS.md` (e.g. `Idioma del proyecto: inglés` or `Idioma del proyecto: español peninsular`). Without it, the global default leaks into a project that should be in another language.
5. **No mandatory flow.** Do not add a "skill flow is the default" section: dotmesh dropped the mandatory flow (ADR 0005). If the user wants it, add at most two lines: commit each green slice on a work branch, and keep long plans in the bitácora (`$BITACORA_DIR/proyectos/<repo>/tareas/<slug>/plan.md`).
6. Do not create `.opencode/skills/` or another local skill source unless the user explicitly asks for project-specific skills and the sync story is documented.
7. `.ai/tmp/` is ignored by the global gitignore; recommend it in the project's `.gitignore` only if the project is shared with people who lack that file.
8. Task artifacts live in the bitácora, not in the repo: do not create `.ai/tasks/` or persistent planning files in the project.
9. Confirm the structure ends up as:
   - `AGENTS.md` (root)
   - shared skills referenced from `~/.agents/skills/`
10. Report what was done and any remaining manual step.
