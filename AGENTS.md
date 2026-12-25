# dotmesh Agent Guide

This file is the single source of truth for agent instructions in this repository. Claude Code reads it via an `@AGENTS.md` import inside `CLAUDE.md`. OpenCode and Codex read it directly.

## Project overview

This repository manages personal dotfiles (macOS and Linux) with **GNU Stow**. Editing files here changes the user's local environment once `make stow` (or `make install`) is run. Treat changes as having a real, machine-wide blast radius.

## Stack

- Primary language: Bash / shell scripts
- Configuration formats: Makefile, JSON, TOML, Markdown
- Framework: none
- Build tool: `make`
- Package manager: npm only for ad hoc tooling via `npx` and the VS Code extension manifest under `vscode/package.json`

## Common commands

```bash
make help        # list targets
make health      # verify zsh, stow, git, delta, starship, code, claude, codex, opencode are installed
make backup      # snapshot existing local config to ~/dotfiles-backup/<timestamp>
make install     # backup + stow + link-skills (full install on a fresh machine)
make stow        # symlink every package into ~
make unstow      # remove the symlinks
make restow      # unstow + stow (run after adding/removing files in a package)
make link-skills # create ~/.claude/skills -> ~/.agents/skills (idempotent)
make sync-claude-settings # push the template's repo-owned keys into ~/.claude/settings.json
make gnome-rice  # dotmesh retint of the GNOME desktop (Linux only)
make clean       # wipe ~/dotfiles-backup/*
```

There is no build step. Verification is `make health`, `make test-flow-hooks` (hooks and settings template) and reloading the shell (`exec zsh`).

## Architecture

This repo is a **Stow farm**. Each top-level directory is a Stow "package" whose internal structure mirrors the target path under `$HOME`. `make stow` links `<pkg>/<path>` to `~/<path>`.

| Package | Links into | Owns |
|---|---|---|
| `shell/` | `~/.zshrc`, `~/.config/shell/` | Zsh + Oh-My-Zsh entrypoint and modular `env/path/functions/aliases/ai.zsh` |
| `git/` | `~/.gitconfig`, `~/.gitignore_global`, `~/.gitmessage` | Git config + delta pager |
| `starship/` | `~/.config/starship.toml` | Prompt |
| `ghostty/` | `~/.config/ghostty/config`, `~/.config/ghostty/themes/dotmesh` | Ghostty terminal config + **dotmesh** theme (Ink + syntax; see `docs/DESIGN.md`). Terminal on Ubuntu; on macOS the terminal is Rex. Its pane and tab keybinds mirror Rex's `ctrl+alt` chords |
| `rex/` | `~/.config/rex/init.lua` | Rex multiplexer key bindings: the `ctrl+b` prefix and the `ctrl+alt` chords of the Voyager's Meta layer (repo keymesh). `docs/TECLADO.md` maps the keyboard to Rex, Ghostty, OmniWM (`make macos-omniwm`, which rewrites only the hotkey bindings in `~/.config/omniwm/settings.luau`) and niri |
| `vscode/` | `~/Library/Application Support/Code/User/` (macOS, via Stow) · `~/.config/Code/User/` (Linux, via `make vscode-install`) | VS Code settings, keybindings (`keybindings.json` cmd+ on macOS · `keybindings.linux.json` ctrl+ on Linux), extensions list, custom themes (active: **dotmesh**), and the **mesh-review** extension (`review-extension/`, installed via `make review-install`, not stowed): line-anchored review comments on any document, stored in `.ai/review/` sidecars that the `doc-review` skill consumes |
| `opencode/` | `~/.config/opencode/` | OpenCode `agents/`, `commands/`, `opencode.json` |
| `codex/` | `~/.codex/` | `config.toml`, `AGENTS.md` (Codex global instructions) |
| `claude/` | `~/.claude/` | Claude Code `CLAUDE.md` (stub `@AGENTS.md`) + `AGENTS.md` (global instructions), `settings.json`, `statusline.sh`, `hooks/`, `agents/`, `commands/`, `output-styles/` (`scribe`), `mcp/`, `mods/` (`formulas`) |
| `agents/` | `~/.agents/skills/` | Canonical agent skills shared across all three AI agents |
| `nvim/` | `~/.config/nvim/` | Neovim configuration (lazy.nvim plugins, lua_ls + marksman + bashls via Mason, opencode.nvim), the **dotmesh** colorscheme (`colors/dotmesh.lua` + `lua/dotmesh/palette.lua`, palette from `docs/DESIGN.md`) and the **mesh-review** client (`lua/mesh_review/`): review threads over the same `.ai/review/` sidecars as the VS Code extension, with per-type inline highlight, sign and shortcuts. Installed via `make stow`; Neovim itself plus the tree-sitter CLI (parser builds for nvim-treesitter `main`) via `make nvim-install` (pinned binaries, no sudo). |
| `niri/` | `~/.config/niri/config.kdl`, `~/.config/{waybar,mako,fuzzel,gtklock,swaylock}/`, wallpapers and the Figtree font under `~/.local/share/` (Ubuntu, via `make niri-config`) | niri compositor config in the Voyager grammar (Super as the WM key, OmniWM parity) plus the desktop around it (waybar, mako, fuzzel, gtklock with swaylock as fallback, and the control panel in `niri/panel/`), which has its own colours taken from the wallpaper, not the terminal palette (`docs/DESIGN.md`, «Escritorio niri»). niri itself is built from source by hand (`docs/INSTALL.md`, Ubuntu 24.04) |
| `gnome/` | `~/.config/gtk-{3,4}.0/gtk.css`, `~/.local/share/backgrounds/dotmesh-mesh-ink.png` (Linux, via `make gnome-rice`) | GNOME desktop retint over Yaru to the dotmesh palette (gtk.css + dconf layer). The mesh PNG is linked but the rice never sets the wallpaper. See `docs/DESIGN.md` |
| `windows-terminal/` | Windows Terminal `LocalState/settings.json` on the Windows side (WSL only, via `make wsl-terminal`) | dotmesh colour scheme and install script |
| `terminal-browser/` | nothing stowed; installs into `~/.local/share/terminal-browser/app` and `~/.local/bin/terminal-browser` (Linux/macOS, via `make terminal-browser-install`) | Terminal Browser, a Chromium drawn inside the terminal through kitty graphics, used to open claude.ai artifacts in a terminal pane next to the conversation. Pinned release plus a patch that turns off site isolation so input reaches the artifact iframe; see `terminal-browser/README.md` |

`claude/.claude/settings.json` is **not** stowed (`claude/.stow-local-ignore`): `make seed-claude-settings` copies it once and never overwrites, so per-machine settings don't show up as uncommitted changes. The cost is that a hook added to the repo never reaches an already-installed machine. `make health` reports that drift and `make sync-claude-settings` merges **only** the repo-owned keys — `hooks`, `permissions.deny` and `sandbox`. Every other key belongs to the machine (`permissions.defaultMode` and `outputStyle` included); a key the template lacks is left untouched, not nulled. A copy of the previous file lands in `~/dotfiles-backup/<timestamp>/`.

`agents/.stow-local-ignore` keeps out of `$HOME` what other tools write inside the package (Claude Code's synced account skills, Terminal Browser's setup link, and the read-only 0-byte `.claude`/`.mcp.json` placeholders the Bash sandbox plants). Declaring the file replaces Stow's built-in ignore list, which is why `^/README\.md` is restated there.

`Makefile:6` defines `PACKAGES` — keep it in sync when adding or removing a package directory. `IS_WSL` drives the WSL-aware logic in `health`, `vscode-install` and `wsl-terminal`. Each target declares its own `.PHONY` on the line directly above its rule; do not reintroduce a global `.PHONY` list, which makes parallel branches conflict on every merge.

Four packages are deliberately **not** in `PACKAGES`: `gnome/` (Linux only, `make gnome-rice`; its dconf layer leaves the wallpaper alone), `niri/` (Linux only, `make niri-config`, which backs up any existing non-link file it would replace and runs `niri validate`), `windows-terminal/` (WSL only, `make wsl-terminal`) and `terminal-browser/` (Linux/macOS, `make terminal-browser-install`, nothing stowed; the pinned release is verified by SHA-256 and a patch turns off Chromium site isolation, acceptable only for the user's own pages, so never run `terminal-browser upgrade` — `make health` reports a missing patch as `sin parche`). `vscode/` carries a `.stow-local-ignore` and `package.json` because it doubles as a publishable theme extension; only `Library/...` is stowed.

## Skills as the integration point

`agents/.agents/skills/<skill>/SKILL.md` is the **single source of truth** for skills. After `make stow` they appear under `~/.agents/skills/`, and after `make link-skills` under `~/.claude/skills/`. OpenCode consumes them via `/setup`, Claude Code discovers them from the symlink, Codex uses `codex/.codex/AGENTS.md` as entry point. Do **not** create a parallel skill source without updating this story and the README; the one exception is the `terminal-browser` skill, linked by that tool's own `setup`.

Process skills (spec, plan, TDD, review, git, ADRs, grilling…) carry `disable-model-invocation: true`: the user invokes them, the model does not load them on its own (ADR 0005). Knowledge skills stay model-invocable: `tool-error-recovery` (the shared policy for failed tool calls: at most one retry, only for clearly idempotent reads; no retries for writes, destructive Git/Stow, authenticated network calls, or mutable MCP calls; preserve exit/status and a redacted stderr summary, then stop after a repeated failure), `security-and-hardening`, the writing set (`castellano-peninsular`, `anti-ai-style`, `plan-documento`, `redaccion-explicativa`), `doc-review` (mesh-review sidecars), `flow-artifacts` (claude.ai artifact pages, Claude Code only) and `handoff`. The catalogue and the reason for each are in `agents/.agents/skills/README.md`. `dotmesh-design` also applies only when invoked. `docs/AST-GREP.md` is the structural-search guide for all three agents.

## Working here

The harness is deliberately thin: global instructions of a few KB, no mandatory flow, no phase hooks. Match effort to scope and use the skills when they help or when the user names one. Spanish text in deliverables loads `castellano-peninsular` and `anti-ai-style`; a long document adds `plan-documento` and `redaccion-explicativa`. When the next safe action depends on a human, ask one closed question with the native tool (`AskUserQuestion` in Claude Code, `question` in OpenCode primary agents; plain text in Codex) and stop; a subagent states the pending decision in its final report.

Commits per green slice on a work branch do not need the user to ask; push, PR and anything on the default branch do. Keep long plans on disk in the bitácora (`$BITACORA_DIR`, default `~/Documents/GitHub/bitacora`, a private repo shared by every project and machine), under `$BITACORA_DIR/proyectos/<repo>/tareas/YYYY-MM-DD-slug/`, and cross session boundaries with `handoff`.

## Subagents, hooks and mods

- **Subagents** (`claude/.claude/agents/`, `opencode/.config/opencode/agents/`): `review`, `security`, `editor`, `maths`, `reviser`. The user or the session calls them when useful; none is a mandatory gate. `build` and `plan` were retired with the flow.
- **Output style `scribe`** (Claude Code) and the `scribe` primary agent (OpenCode) drive conversational review of mesh-review comments. There is no default style; the statusline prints the style only when one is set.
- **Hooks** registered in the template: `block-dangerous-git` (`PreToolUse` on Bash), `explain-sandbox-failure` (`PostToolUseFailure` on Bash) and `handoff-signal` (`PreToolUse` on Skill, injects recent handoff documents as data when a BAIT day-close or day-open skill runs). None blocks except the git guardrail. `make test-flow-hooks` covers them and the template.
- **Mods**: `formulas` (`claude/.claude/mods/formulas/`) shows LaTeX in assistant messages as Unicode on `classic.MessageDisplay`; only the terminal changes. `claude-session.zsh` adds it to `CLAUDE_CODE_PLUGIN_DIRS` by name (a mod runs outside the Bash sandbox) and hands over the checkout's path, not `~/.claude/mods/`, because Claude Code refuses a module that resolves outside the plugin directory. It does not run in a session signed in to a Team organization. Tests: `node --test scripts/test-mod-formulas.mjs`.
  `contexto` draws a band above the prompt with repo, branch, ticket key from the branch name, uncommitted files and a worktree mark. `silencio` strips known noise from Bash output (sandbox refusals for telemetry hosts, npm update notices) and keeps every other refusal. `diario` writes one JSON per session to `$BITACORA_DIR/registro/` (machine, start, end, active minutes, turns and a slice per repo and branch; no prompt text) and does nothing where the bitácora is not cloned. `claude-session.zsh` loads all four by name. Tests: `claude plugin test claude/.claude/mods/<mod>`.

## The Bash sandbox

`sandbox.enabled` is on in the template and is the guardrail that matters, because `permissions.defaultMode` is `bypassPermissions`. Writable: the working directory, the session temp dir, `~/.npm` and the bitácora's data folders. `stow`, `make` and `gh` are excluded and run outside, only when called bare. The rules the agent follows are in `claude/.claude/AGENTS.md`; the reasoning, the allowed domains and every measurement are in [`docs/SANDBOX.md`](docs/SANDBOX.md). The template reaches a machine only through `make sync-claude-settings`.

### Continuous review with scribe

In Claude Code, `scribe` runs as a watcher: drive `/loop` over `mesh-review project --pending <doc>`; each iteration finds work or doubles the interval (ceiling 10 minutes). `project --pending` returns the threads whose last non-retracted message is not from an AI author, or with a `thread.assigned` event newer than it. The CLI is `agents/.agents/skills/doc-review/bin/mesh-review.mjs`; the cycle is described in `claude/.claude/output-styles/scribe.md`. OpenCode and Codex have no `/loop`: run the command by hand at the start of a session and after each human save.

## Three-agent parity

OpenCode, Claude Code and Codex stay functionally equivalent so the user can switch between them without changing workflow. Codex carries the same vocabulary in `codex/.codex/AGENTS.md`.

| Concern | OpenCode | Claude Code | Codex |
|---|---|---|---|
| Memory file | reads `AGENTS.md` directly | `CLAUDE.md` stubs importing `AGENTS.md` via `@AGENTS.md` | `~/.codex/AGENTS.md` plus project `AGENTS.md` |
| Skills | `~/.agents/skills/` | `~/.claude/skills/` symlinked to `~/.agents/skills/` | shared skills from `~/.agents/skills/` |
| Primary agent / style | `maker` (lean default, native `question`) and `scribe` as `mode: primary` | no default style; `scribe` output style on demand | workflow notes in `codex/.codex/AGENTS.md` |
| Subagents | `~/.config/opencode/agents/` (5: review, security, editor, maths, reviser) | `~/.claude/agents/` (same 5) | helper passes in `codex/.codex/AGENTS.md` |
| Commands | `/setup`, `/super-git`, `/checkpoint`, `/check-last` | `/setup`, `/super-git` | natural-language equivalents |
| MCP | `opencode.json` | `claude/.claude/mcp/` reference + `~/.claude.json` | `[mcp_servers.*]` in `config.toml` |
| Destructive-git guardrail | per-agent bash permission frontmatter | `PreToolUse` hook `block-dangerous-git.sh` (blocks `reset --hard`, `clean -f`, `branch -D`, `checkout/restore .`, force-push and any push to the default branch) | sandbox + approval prompts |
| Context counter | TUI indicator | `statusline.sh` (model, context bar, branch, cost) | TUI indicator |

## Conventions to respect

- **Defensive, idempotent shell scripts.** `scripts/backup-current-config.sh` is the model: `set -e`, `mkdir -p`, gated `[ -e ]` checks, no destructive defaults.
- **No secrets in the repo.** Loaded out-of-band; see `docs/SECRETS.md`. MCP servers get secrets via environment variables.
- **No LLM authorship in Git metadata.** No `Co-authored-by`, `Generated-by`, `Signed-off-by`, branch slugs or similar naming Codex, Claude, OpenCode, Copilot, ChatGPT or any agent, unless the user asks for that exact attribution.
- **Autonomous Git flow.** `/super-git` manages the non-destructive lifecycle end to end (fetch, fast-forward when safe, branch, incremental semantic commits, verification, push, PR), branch-first and slice by slice. It never permits force-push, destructive resets/cleans, discarding work, staging secrets, pushing to the default branch or changing Git identity without explicit confirmation.
- **No destructive Stow/Git operations unasked.** `unstow`, `restow`, `clean`, `git reset --hard` touch live user state.
- **README and most docs are in Spanish (peninsular).** Match the existing language.
- **Theme colours start from `docs/DESIGN.md`**, the single source for the VS Code, Ghostty, Starship, delta and GNOME surfaces. Change colours there first, then propagate.
- **Decisions** that someone might want to revisit go in `docs/adr/`.

## AI workspace artifacts policy

Task artifacts live outside the repos, in the bitácora: `$BITACORA_DIR` (default `~/Documents/GitHub/bitacora`), a private Git repo that also holds the work log the `diario` mod writes. Its README describes the layout and the reports.

- Do **not** create `SPEC.md`, `PLAN.md`, `TODO.md`, `NOTES.md`, `CHECKPOINT.md` at the repo root unless asked.
- Default: work in conversation. Persist artifacts only when asked, when the task is long, or when context loss is a real risk.
- Persistent planning, handoffs and checkpoints go in `$BITACORA_DIR/proyectos/<repo>/tareas/YYYY-MM-DD-slug/`, where `<repo>` is the main checkout's directory name. Scratch stays in the repo's `.ai/tmp/` (ignored globally), and mesh-review sidecars in `.ai/review/`, because they anchor to the repo's documents.
- The sandbox template allows writes to the bitácora's data folders only, `proyectos/` and `diario/` under `~/Documents/GitHub/bitacora` (not its `scripts/` or `.git/`, see `docs/SANDBOX.md`); a different `$BITACORA_DIR` needs its own entries.
