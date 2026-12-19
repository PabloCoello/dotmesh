---
description: Initialize this workspace for the dotmesh agent system. Like /init but also wires shared skills and the AGENTS.md ↔ CLAUDE.md import.
---

Initialize this workspace for the dotmesh agent system. This is the dotmesh-specific complement to the native `/init` — they coexist; `/init` writes a generic CLAUDE.md, `/setup` wires this workspace into the shared agent setup.

Steps:

1. **Memory file**.
   - If `AGENTS.md` does not exist: ask the user whether to (a) run native `/init` first to generate a draft and then convert, (b) generate `AGENTS.md` directly here, or (c) skip. Default to (a) if the project already has substantial code.
   - Ensure `CLAUDE.md` is a one-line stub containing exactly `@AGENTS.md` so Claude Code reads the shared file via import.
   - If `CLAUDE.md` already exists with other content, propose merging that content into `AGENTS.md` and replacing `CLAUDE.md` with the stub. Wait for user confirmation before writing.

2. **Detect project stack**: language, framework, build tool, package manager. Reflect this in `AGENTS.md` under a "Stack" or "Common commands" section if missing.

3. **Confirm `AGENTS.md` covers**: project overview, common commands (build, test, lint, dev), boundaries (Always do / Ask first / Never do), and a pointer noting that shared skills live at `~/.claude/skills/` (symlinked to `~/.agents/skills/`).

   - **Pin the project language.** The global `~/.claude/AGENTS.md` defaults user-facing prose to peninsular Spanish for the whole machine. Determine this project's prose language — match the existing docs; if the repo is clearly English (or has no Spanish prose), treat it as English — and write an explicit line in the local `AGENTS.md` (e.g. `Idioma del proyecto: inglés` or `Idioma del proyecto: español peninsular`). Without it, the global default leaks into a project that should be in another language.

4. **No mandatory flow.** Do not add a "skill flow is the default" section: dotmesh dropped the mandatory flow (ADR 0005). If the user wants it, add at most two lines: commit each green slice on a work branch, and keep long plans in the bitácora (`$BITACORA_DIR/proyectos/<repo>/tareas/<slug>/plan.md`).

5. **Skills source**.
   - Verify `~/.claude/skills` exists and is a symlink to `~/.agents/skills`. If not, instruct the user to run `make link-skills` from the dotmesh repo and stop.
   - Do **not** create `.claude/skills/` inside the project unless the user explicitly asks for project-specific skills and the sync story is documented.

6. **Workspace artifacts policy**.
   - `.ai/tmp/` is ignored by the global gitignore; recommend adding it to the project's `.gitignore` only if the project is shared with people who lack that global file.
   - Task artifacts live in the bitácora, not in the repo: do **not** create `.ai/tasks/` or any persistent planning files in the project.

7. **Final structure check**. The workspace should end up with:

   - `AGENTS.md` at root (canonical instructions).
   - `CLAUDE.md` at root containing only `@AGENTS.md`.
   - Shared skills referenced from `~/.claude/skills/` (no local duplicate).

8. **Report**: list what was done, what was skipped, and any remaining manual step.

Do not commit. Do not push. Do not modify code outside the files listed above.
