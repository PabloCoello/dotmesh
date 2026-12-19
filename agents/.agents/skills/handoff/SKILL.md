---
name: handoff
description: Compact the current conversation into a handoff document so another agent can pick up the work. Use when switching between OpenCode, Claude Code and Codex mid-task, or when ending a session with work still in flight.
---

Write a handoff document summarising the current conversation so a fresh agent can continue the work.

Where to save it:

- **Long, multi-session implementation** tied to a task → the bitácora, `$BITACORA_DIR/proyectos/<repo>/tareas/<YYYY-MM-DD-slug>/handoff.md` (default `~/Documents/GitHub/bitacora`; durable, versioned in a private repo, the next session knows where to look). `<repo>` is the main checkout's directory name, also from a worktree.
- **Short, throwaway** continuation → the OS temporary directory (or `.ai/tmp/`).

Never the workspace root.

Include:

- **Goal** — what we're trying to achieve.
- **State** — what's done, what's in flight, what's blocked.
- **Decisions** — choices made and why. Reference ADRs, PRDs, plans, issues, commits and diffs by path or URL; don't duplicate them.
- **Next steps** — the concrete next actions.
- **Suggested skills** — which skills the next agent or the user should invoke (e.g. `grilling`, `incremental-implementation`; process skills are user-invoked in Claude Code).

Redact secrets, tokens, and personal data. If the user described what the next session is for, tailor the document to that.

---
Adapted from `handoff` in [mattpocock/skills](https://github.com/mattpocock/skills) (MIT). Fits the three-agent parity goal: hand off between OpenCode, Claude Code and Codex mid-task.
