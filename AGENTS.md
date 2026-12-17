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

There is no test, lint, or build step — this repo is configuration, not code. Verification is `make health` and reloading the shell (`exec zsh`).

## Architecture

This repo is a **Stow farm**. Each top-level directory is a Stow "package" whose internal structure mirrors the target path under `$HOME`. `make stow` links `<pkg>/<path>` to `~/<path>`.

| Package | Links into | Owns |
|---|---|---|
| `shell/` | `~/.zshrc`, `~/.config/shell/` | Zsh + Oh-My-Zsh entrypoint and modular `env/path/functions/aliases/ai.zsh` |
| `git/` | `~/.gitconfig`, `~/.gitignore_global`, `~/.gitmessage` | Git config + delta pager |
| `starship/` | `~/.config/starship.toml` | Prompt |
| `ghostty/` | `~/.config/ghostty/config`, `~/.config/ghostty/themes/dotmesh` | Ghostty terminal config + **dotmesh** theme (Ink + syntax; see `docs/DESIGN.md`). Terminal on Ubuntu; on macOS the terminal is Rex, which this repo does not configure |
| `vscode/` | `~/Library/Application Support/Code/User/` (macOS, via Stow) · `~/.config/Code/User/` (Linux, via `make vscode-install`) | VS Code settings, keybindings (`keybindings.json` cmd+ on macOS · `keybindings.linux.json` ctrl+ on Linux), extensions list, custom themes (active: **dotmesh**), and the **mesh-review** extension (`review-extension/`, installed via `make review-install`, not stowed): line-anchored review comments on any document, stored in `.ai/review/` sidecars that the `doc-review` skill consumes |
| `opencode/` | `~/.config/opencode/` | OpenCode `agents/`, `commands/`, `opencode.json` |
| `codex/` | `~/.codex/` | `config.toml`, `AGENTS.md` (Codex global instructions) |
| `claude/` | `~/.claude/` | Claude Code `CLAUDE.md` (stub `@AGENTS.md`) + `AGENTS.md` (global instructions), `settings.json`, `statusline.sh`, `hooks/`, `agents/`, `commands/`, `output-styles/`, `mcp/`, `mods/` |
| `agents/` | `~/.agents/skills/` | Canonical agent skills shared across all three AI agents |
| `nvim/` | `~/.config/nvim/` | Neovim configuration (lazy.nvim plugins, lua_ls + marksman + bashls via Mason, opencode.nvim), the **dotmesh** colorscheme (`colors/dotmesh.lua` + `lua/dotmesh/palette.lua`, palette from `docs/DESIGN.md`) and the **mesh-review** client (`lua/mesh_review/`): review threads over the same `.ai/review/` sidecars as the VS Code extension, with per-type inline highlight, sign and shortcuts. Installed via `make stow`; Neovim itself plus the tree-sitter CLI (parser builds for nvim-treesitter `main`) via `make nvim-install` (pinned binaries, no sudo). |
| `gnome/` | `~/.config/gtk-{3,4}.0/gtk.css`, `~/.local/share/backgrounds/dotmesh-mesh-ink.png` (Linux, via `make gnome-rice`) | GNOME desktop retint over Yaru to the dotmesh palette (gtk.css + dconf layer). The mesh PNG is linked but the rice never sets the wallpaper. See `docs/DESIGN.md` |
| `windows-terminal/` | Windows Terminal `LocalState/settings.json` on the Windows side (WSL only, via `make wsl-terminal`) | dotmesh colour scheme and install script |
| `terminal-browser/` | nothing stowed; installs into `~/.local/share/terminal-browser/app` and `~/.local/bin/terminal-browser` (Linux/macOS, via `make terminal-browser-install`) | Terminal Browser, a Chromium drawn inside the terminal through kitty graphics, used to open claude.ai artifacts in a terminal pane next to the conversation. Pinned release plus a patch that turns off site isolation so input reaches the artifact iframe; see `terminal-browser/README.md` |

`claude/.claude/settings.json` is **not** stowed (`claude/.stow-local-ignore`): `make seed-claude-settings` copies it once and never overwrites, so per-machine settings don't show up as uncommitted changes. The cost is that a hook added to the repo never reaches an already-installed machine. `make health` reports that drift and `make sync-claude-settings` merges **only** the repo-owned keys — `hooks` (it registers repo files), `permissions.deny` (policy, not preference) and `sandbox` (containment cannot depend on remembering). Every other key belongs to the machine and is left alone, `permissions.defaultMode` included; a key the template lacks is left untouched rather than nulled. A copy of the previous file lands in `~/dotfiles-backup/<timestamp>/`.

`agents/.stow-local-ignore` keeps out of `$HOME` what other tools write inside the package. `~/.agents/skills/` is a real directory with one symlink per file, but while Stow had it folded, whatever a tool wrote there landed in the repo: Claude Code's synced account skills (`synced/`, 4.2 MB) and Terminal Browser's setup link. Both already exist in `$HOME` as real files, so `stow agents` aborted on the conflict — and since the `stow` target ends in `|| exit 1`, that one directory made `make stow` and `make install` fail for every package. The same file drops `.claude` and `.mcp.json`, the read-only 0-byte placeholders the Bash sandbox plants and a hard-killed session leaves behind; an empty `.mcp.json` linked into `$HOME` breaks every session opened below it. Declaring the file replaces Stow's built-in ignore list, which is why `^/README\.md` is restated there — the convention the other packages follow.

`Makefile:6` defines `PACKAGES` — keep this list in sync when adding or removing a package directory. `IS_WSL`, computed just below, drives WSL-aware conditional logic in `health`, `vscode-install` and `wsl-terminal`.

Each target declares its own `.PHONY` on the line directly above its rule. Do not reintroduce a single global `.PHONY` list: it is one line every branch that adds a target has to edit, so parallel branches conflict there on every merge. When you add a target, add its `.PHONY` next to it and put the rule somewhere no other in-flight branch is already inserting one.

The `vscode/` package contains a `.stow-local-ignore` and `package.json` because the directory doubles as a publishable VS Code theme extension; only the `Library/...` subtree is intended to be stowed.

The `gnome/` package is Linux-only and intentionally **not** in `PACKAGES`: `make stow` skips it, and `make gnome-rice` both links its files (via `stow gnome`) and applies the dconf layer (`gnome/scripts/apply-rice.sh`). Its `.stow-local-ignore` keeps `scripts/` and `README.md` out of `$HOME`. The dconf layer deliberately leaves `org.gnome.desktop.background` alone: `apply-rice.sh` used to point it at the mesh PNG, so every run overwrote the wallpaper the user had chosen. The PNG is still linked into `~/.local/share/backgrounds/`, and `gnome/README.md` gives the two `gsettings` lines that set it by hand.

The `windows-terminal/` package is WSL-only and intentionally **not** in `PACKAGES`: `make stow` skips it, and `make wsl-terminal` applies it from inside a WSL distro (`windows-terminal/scripts/install.sh`). It writes the dotmesh colour scheme into the Windows Terminal `LocalState/settings.json` on the Windows side.

The `terminal-browser/` package is Linux/macOS-only and intentionally **not** in `PACKAGES` nor in `make install`: nothing in it is stowed, and its patch turns off Chromium site isolation, which is acceptable only for the user's own pages (the rules are in its README, and repeated in the three global instruction files because the skill is linked globally). `make terminal-browser-install` runs `terminal-browser/scripts/install.sh`: the pinned release, verified by SHA-256, no sudo, idempotent, then `harden.sh` (web MIDI denied, downloads cancelled), `tune.sh` (painting capped at 30 fps: on Linux every frame is copied by CPU, and at the display rate the browser pegs a core and input lags) and `site-isolation.sh`. The AppArmor profile that upstream writes with sudo is printed as a one-time step instead. Never run `terminal-browser upgrade`: it skips the pin and silently drops the patch, and `make health` reports that as `sin parche`. Upstream's `setup`, which the installer runs and the CLI reruns after every upgrade, touches two things outside the app. It links its agent skill into `~/.claude/skills`, `~/.agents/skills` and `~/.codex/skills` as symlinks into the install, a second skill source that is accepted because it versions with the binary it describes. And it adds `terminal.integrated.enableImages` to VS Code's `settings.json`, a symlink into this repo that already carries the line. The terminal that hosts the pane must support kitty graphics (Ghostty does).


## Skills as the integration point

`agents/.agents/skills/<skill>/SKILL.md` is the **single source of truth** for skills. After `make stow`, the same files appear under `~/.agents/skills/`, and after `make link-skills`, also under `~/.claude/skills/` (symlink). Each agent then picks them up:

- **OpenCode** consumes them via `/setup` (see `opencode/.config/opencode/README.md`).
- **Claude Code** discovers them automatically from `~/.claude/skills/` (the symlink).
- **Codex** uses `codex/.codex/AGENTS.md` as its entry point.

Do **not** create a parallel skill source (e.g. `.opencode/skills/`, an upstream marketplace plugin) without updating the sync story here and in the README. The one exception is the `terminal-browser` skill, linked by that tool's own `setup` into the installed app (see the `terminal-browser/` paragraph above).

The daily core pack lives in `agents/.agents/skills/README.md`. `tool-error-recovery` is the shared policy for failed tool calls: at most one retry, only for clearly idempotent reads; no retries for writes, destructive Git/Stow, authenticated network calls, or mutable MCP calls; preserve exit/status and a redacted stderr summary, then stop after a repeated failure. `anti-ai-style` and `castellano-peninsular` are intentional local additions on top of the core pack — keep them. So are `plan-documento` and `redaccion-explicativa`, which cover what those two do not: the first plans a long document before drafting it (reader, narrative arc, where each concept is introduced and at what depth, a brief per section) and leaves the template in `.ai/tasks/<slug>/plan-documento.md`; the second fills it, carrying the reader through the text instead of compressing it. The writing skills split by phase: plan, then draft, then `castellano-peninsular` and `anti-ai-style` on review, and the `editor` checks the draft against the plan. So are the grilling skills (`grilling`, `grill-me`, `domain-modeling`) and `handoff`, adapted from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT). They complement the divergent-exploration stance now folded into `grilling`, `idea-refine` and the `maker` persona (the former `debate` agent). `dotmesh-design` is a further local addition: the personal design system (Paper · Ink · Syntax) packaged as a skill. It carries `disable-model-invocation`, so it applies only when invoked explicitly with `/dotmesh-design`, never automatically. It is a snapshot export that distils the visual language whose source of truth remains `docs/DESIGN.md`. `doc-review` is a local addition paired with the mesh-review VS Code extension: it teaches an agent to read the `.ai/review/` JSON sidecars of line-anchored review comments (schema at `agents/.agents/skills/doc-review/schema.json`), act on the document by type and priority, and close the review by marking each comment resolved. `flow-artifacts` is a further local addition, Claude Code only: when a phase of the flow asks the user to read a lot or decide several things at once (grilling three or more independent closed questions, reviewing a long spec, reporting measured results, following a long run) it publishes a claude.ai artifact page in the dotmesh palette. The page opens with a plain-language summary and folds the detail; the user refines it with anchored comments sent to Claude and answers closed choices with a click, which comes back to the session as a republish. Whether a phase gets a page is decided per phase. It layers on the bundled `artifact-design` skill and needs the Artifact tool, so OpenCode and Codex skip it. `docs/AST-GREP.md` is the structural-search guide (`ast-grep`) for all three agents; it was the `structured-search` skill until 2026-10-04.

## Skill flow is the default, not a request

The engineering core pack is **opt-out, not opt-in**. On any non-trivial change, load and follow the matching skill at each phase on your own initiative — the user naming a skill is a shortcut, never a precondition. Don't ask permission to load a core-pack skill and don't make a show of it — but **do actually load it** (invoke the Skill tool) at the phase it owns, so you act on its full `SKILL.md`, not a half-remembered version. "Don't narrate" means skip the play-by-play, not skip the skill: a one-line note is fine, a paragraph of meta-commentary is not.

Default flow for a code change, and the skill that owns each phase:

1. Figuring out what to build → pick one ideation door (see the rule below).
2. New feature or non-trivial change with no spec → `spec-driven-development`, then `planning-and-task-breakdown`.
3. Behaviour that depends on external docs, versions or APIs → `source-driven-development`.
4. **Before writing code** → walk the YAGNI gate in `code-simplification` ("Don't write it in the first place").
5. Implementing → `incremental-implementation` (thin slices) + `test-driven-development` (prove each slice).
6. Tests, build or runtime failing → `debugging-and-error-recovery`; failed tool calls → `tool-error-recovery` before any retry.
7. Before merge → `code-review-and-quality`; security-sensitive surface → `security-and-hardening`.
8. Working code heavier than needed → `code-simplification`.
9. Commits, branches, PR → `git-workflow-and-versioning` (full lifecycle via `/super-git`, which requires explicit user invocation).
10. Durable decision or interface change → `documentation-and-adrs`; new or sharpened domain terminology → `domain-modeling` (maintains `CONTEXT.md`).
11. Switching agents mid-task, or pausing with work in flight → `handoff`.

`docs/FLUJO-MAKER.md` holds the diagram of this flow: skills and subagents per phase, the transversal skills, and the hook safety net.

### Waiting for user input

When the next safe action depends on a human decision, load `wait-for-user`.
OpenCode primary agents should use the native `question` tool when available:
ask one closed question, put the recommended option first, avoid secrets, and do
not call any other tool until the user answers.

For subagents, Claude, Codex or any text-only hand-off, use the
interoperable contract and then stop the turn:

```text
WAIT_FOR_USER: <decisión concreta>
```

The decision must be specific enough to act on. OpenCode subagents must return
the textual signal to the primary agent rather than calling `question`. Do not
poll, sleep, spawn more agents, continue with assumptions or ask for secret
values in chat.

### Ideation: which door

Two doors share the "what to build" phase. Pick by what you have and what you want — only one fires at a time:

- `idea-refine` — the idea is still **vague or unformed**. Shapes a rough concept into something concrete enough to act on.
- `grilling` / `grill-me` — you have a **forming plan** and want to **nail it down**: a convergent, one-question-at-a-time interview that resolves the decision tree and ends ready to build. `grilling` also records a glossary and ADRs when the plan needs them.

For **divergent pushback** (competing framings, assumptions challenged, deliberately *not* converging) there is no separate agent: the `maker` persona holds more than one framing on its own initiative, and `grilling` carries the "don't close prematurely" stance inherited from the former `debate` agent.

Rule of thumb: **no shape yet → `idea-refine`; ready to converge → `grilling`; want to be challenged → ask `maker` to hold competing framings.**

Enforcement rules:

- **Match effort to scope.** Trivial single-file, single-function edits skip the flow. The flow is mandatory for anything touching multiple files or introducing behaviour. For a multi-file change with **three or more distinct steps**, write at least a short `.ai/tasks/<slug>/plan.md` before coding and then implement it inline; reserve subagent orchestration for work that does not fit one session, needs an isolated tree or toolset, or has phases that can run in parallel.
- **Specificity wins.** When two skills overlap, the more specific phase owns the rule; the conventions in this file override any skill.
- **Spanish text in deliverables** (READMEs, docs, reports, fichas, visible UI text in a frontend, slide decks) loads `castellano-peninsular` and `anti-ai-style`; the first routes UI text and slides to their own files, where some prose rules do not apply. A document of more than a few sections adds `plan-documento` before drafting, approved by the user when it is long or goes to a client, and `redaccion-explicativa` while drafting. Chat replies load neither: they are working conversation, not final output. When the user asks for an explanation in chat, give it in business terms — what it does, why it matters, what changes — with technical detail as support, not as the lead.

## Long implementations and context

Quality degrades well before the context window fills (around 100k tokens, regardless of a 1M window). Don't fight this by stuffing more into one session — keep the durable truth on disk and the live context lean.

- **The plan lives on disk, not in context.** `planning-and-task-breakdown` writes the plan and a phase checklist to `.ai/tasks/<slug>/plan.md`. That file is the source of truth; the conversation is disposable. Mark phases done there as you go.
- **Commit per slice — automatic, not "on request".** `incremental-implementation` means each completed, green slice is committed **on the working branch** as you go. These per-slice checkpoints do **not** require the user to ask first: the "commit and push only when asked" rule governs **push, PR, and committing on the default branch** — not the incremental commits of an already-approved implementation on a work branch. If you're on the default branch, create a work branch first, then commit each slice. Git history is durable state a fresh session can read to re-orient. `/super-git` is the lifecycle arm of this: sync, push and PR are a single finalization step once the slices land. This is the rule the exam found least respected — zero commits across nine runs that were writing code — so `verify-slice-commit.sh` blocks the stop when a file the session edited is still uncommitted.
- **Watch the counter.** The statusline shows absolute tokens (`~/.claude/statusline.sh`): gold at ~90k means wrap up the current phase; rose at ~160k means stop and hand off.
- **Inline is the default; delegate when the work does not fit one session.** Measured on 2026-09-02 (I2 of the maker-flow exam: five dependent phases, inline against orchestrated, three runs each): both arms scored 31/31 on the hidden tests, late phases included; the orchestrated arm cost 4.87× and took 6.66× longer; and the orchestrator's peak context did **not** drop (108.2k inline against 111.6k orchestrated) — it reads the summaries, verifies them and runs the gates, so it ends up just as loaded. The inline arm reached 100–116k, the zone this file calls degraded, and did not degrade. So drive the phases inline with the plan on disk, and delegate to `build` for a concrete reason: the work genuinely does not fit one session, a phase needs an isolated tree or toolset, or independent phases can run in parallel. Several phases on their own is not that reason. When you do delegate, the split still holds: `build` has no `Agent` in its tool allowlist, so it self-checks with the `code-review-and-quality` and `security-and-hardening` skills, and the **orchestrator** runs the blocking `review`/`security` subagents over the commits each phase landed (`maths` too when relevant).

- **The gate closes before the turn does.** Every `Agent` launch here returns `async_launched`: the subagent runs in the background and its report arrives later as a task notification. Delegating `review`/`security` and then closing the turn therefore ships unreviewed work while claiming the opposite — measured in I1 of the same exam, along with a `blocker` that the principal received and never mentioned. Wait for the notification, read the report, and name every `blocker` when you close, whether you fixed it or decided not to. A blocker never closes in silence. `close-review-gate.sh` blocks the stop when either half is missing.
- **Cross real session boundaries with `handoff`.** When you stop for the day, `handoff` writes the curated state to `.ai/tasks/<slug>/handoff.md`. The next session reads it — or orients itself from git history and `.ai/tasks/` — and continues.

## Personas and subagents

The agent system has two layers, identical in concept across the three tools.

- **Two personas** — the stance you operate in: `maker` (engineering: spec → plan
  → build → review → security, driving the phases itself and gating each one)
  and `scribe`
  (prose/research: outline → draft → editor). They are output styles in Claude
  Code (`~/.claude/output-styles/`, configured via `outputStyle` in `settings.json`, default
  `maker`), `mode: primary` agents in OpenCode (native selector), and workflow
  modes in Codex. The active persona is meant to be visible — the Claude
  statusline prints it.

- **Seven subagents** — the workers a persona delegates to, never switched into by
  hand: `build`, `plan`, `review`, `security`, `editor`, `maths`, `reviser`. Their
  descriptions carry "use proactively" triggers so delegation fires on the
  situation, not on the user naming them. Four hooks are the safety net under
  the contract. `remind-load-skills` and `remind-review-gate` gate a subagent
  before it commits. `close-review-gate` and `verify-slice-commit` fire on
  `Stop`, which only the principal reaches: the first refuses to close a turn
  that left a gate unharvested or a `blocker` unnamed, the second one that left
  an edited file uncommitted. Of the four, three ever block: the two `Stop`
  hooks, once per session, and `remind-review-gate` inside a subagent, once per
  task. A hook that loops is worse than no hook, and there used to be a fifth
  that proved it: `verify-phase-close` returned `additionalContext` on
  `SubagentStop` to hand the orchestrator the state of the tree. That field does
  not reach the orchestrator. For `Stop` and `SubagentStop` it is feedback that
  continues the conversation, so it re-invoked the subagent until the runtime cap
  of eight ended the turn. Measured across the whole transcript corpus on
  2026-09-13: 68 subagents finished with about eight extra turns, and the real
  summary was buried under an `Ok.` or a bare `.` that the orchestrator received
  in its place. So no hook hands the orchestrator the state of the repository
  after a phase.

  The `cierre-fase` mod does (`claude/.claude/mods/cierre-fase/`). A mod is not a
  hook: it runs as middleware inside Claude Code and can rewrite what reaches the
  model. When an `Agent` call returns, foreground or as a background
  `<task-notification>`, it adds to the report a `<repo-state>` block it measured
  itself: commits on `HEAD` since launch, branch, and uncommitted files. It
  rewrites the message on `session.append`, because rewriting the tool's `text`
  does not reach the model. The block carries a random nonce per process, so a
  subagent cannot forge or suppress it without reading the orchestrator's
  transcript; `<` and `&` are escaped and lines capped, so git output cannot
  close the block, and the block says its subjects and file names are data, not
  instructions. It skips worktree-isolated agents, whose commits land in another
  tree. It runs git with `core.fsmonitor=false` and `--no-optional-locks`,
  because the mod runs outside the Bash sandbox and a repo's own `.git/config`
  could otherwise name a command for it to run. Measured on 2.1.303 with Haiku
  subagents: the orchestrator named the real state 0/4 times without the mod and
  4/4 with it, a forged block in the report included.

  The directory reaches `$HOME` with `make stow`, and `claude-session.zsh` adds
  the mods it names to `CLAUDE_CODE_PLUGIN_DIRS`. `.zshrc` sources that file; on
  a bash-only machine a local `~/.bashrc` line does it. So the mod loads in every
  session started from such a shell, headless harnesses included, but not from
  launchers that never source it (cron, systemd). The loader names each mod
  rather than loading whatever the directory holds, because a mod runs outside
  the sandbox. It hands over the checkout's path, resolved through the stowed
  `register.js` with `readlink -f`, not `~/.claude/mods/`: Stow links each file
  back into the repo, and Claude Code refuses a module that resolves outside its
  plugin directory (`Path escapes plugin directory` in the debug log). That is
  how the first interactive test came back without the block while every
  `claude -p` run, given the repo path directly, had it. On macOS before 12.3
  there is no `readlink -f`, and the mod silently stays unloaded. The sandbox
  does not stop a confined command from writing under `claude/.claude/` in this
  checkout, which is the risk `hooks/` already carries. And a bench arm launched from a shell that sourced the file carries
  the mod too; unset the variable when an arm must run without it. Without the
  block, an orchestrator reads the state with `git log` and `git status`.

  The loader names a second mod, `formulas` (`claude/.claude/mods/formulas/`),
  which sits outside the flow. On `classic.MessageDisplay` it shows the LaTeX in
  an assistant message as Unicode: `$x^2$` reads x², `\(\alpha \leq \beta\)`
  reads α ≤ β, and `$$…$$` or `\[…\]` on lines of their own get an indented
  line. Only the terminal changes; the stored message and what the model reads
  stay as written. It skips fenced blocks and inline code, leaves money alone
  with pandoc's rule (no space inside the `$` pair, no digit after the closing
  one) and shell variables by refusing a closing `$` followed by a letter
  (`$HOME/$USER`), and escapes leftover `*` and `_` so markdown does not turn
  them into emphasis. A display block that spans flushes is held until it
  closes, but only when the opener stands alone or is followed by LaTeX, and
  it is released raw on a code fence, after twenty lines, or when the message
  ends first. A span with a command the converter does not know (`\hat`, or
  the `\d` of a regex) is left exactly as written rather than half converted.
  Matrices, stacked fractions and limits above or below are out of scope. The
  hook runs in the UI process, so it is bounded: lines over 10,000 characters
  pass through, nesting stops at 100 levels, a closer missing from a line is
  searched once, and at most 32 messages keep state. It runs no commands.
  Tests: `node --test scripts/test-mod-formulas.mjs`.

  Neither mod runs in a session signed in to a Team organization. Measured on
  2026-11-02 against v2.1.316 with `claude -p --debug-file`: Claude Code seats
  its bundled `cc-plugin-sec-default` in the outermost tier (`seated outermost:
  the organization is team`), and that plugin hooks `session.append` and
  `classic.*`, then passes both on past the user tier
  (`cierre-fase: session.append bypassed by cc-plugin-sec-default (tier user)`,
  the same line for `formulas` on `classic.MessageDisplay`). Both mods still
  load; they just never receive the event, and each prints one notice per
  session saying so. Nothing in this repo can change the order, since a user
  plugin cannot sit above a builtin seated in `prepend`. So on a Team account
  `cierre-fase` adds no `<repo-state>` block, the 4/4 above does not hold, and
  the orchestrator reads the state with `git log` and `git status`;
  `formulas` leaves LaTeX raw. Whether a plugin the organization's admin lists
  as managed escapes the bypass is untested.

  The template registers seven hooks in total. Besides the four above, three
  are documented with what they serve: `block-dangerous-git` (parity table),
  `explain-sandbox-failure` (the sandbox paragraph below) and
  `handoff-signal.sh` (`PreToolUse` on `Skill`), which injects the recent
  handoff documents, as data, when a BAIT day-close or day-open skill is
  invoked. The last sits outside the flow, and none of the three blocks.
- **The Bash sandbox** — `sandbox.enabled` is on in the template, so every Bash
  command Claude runs is confined by the OS: writable are the working directory,
  the session temp directory, and `~/.npm`; everything else under `$HOME` is
  not.
  This is the guardrail that matters most here, because `permissions.defaultMode`
  is `bypassPermissions` on this machine and the prompts are gone. On Linux it
  needs `bubblewrap` and `socat`; `make health` reports them, and
  `failIfUnavailable: true` makes a session without them fail at startup instead
  of carrying on unconfined with a warning.

  Three commands are listed in `excludedCommands` and run outside it, each for a
  measured reason: `stow` and `make` write all over `$HOME`, which is the
  product; and `gh` reads its token from the keyring over D-Bus, so
  inside the sandbox it silently degrades to anonymous (`gh api /rate_limit`
  returns 60 instead of 5000). Exclusion applies to the command Claude runs
  directly, not to what a script it launches runs: a command inside a shell
  script inherits the sandbox.

  **The exclusion reaches only the bare command, and that is new.** Measured on
  2026-09-14 and again on 2026-09-20 against v2.1.274: when any first-level
  command of a chained call was excluded, the **whole call** ran outside the
  sandbox — `gh --version >/dev/null; echo "$TMPDIR"` returned an empty
  `TMPDIR` and saw 826 host processes, against 6 from inside. Re-measured on
  2026-10-02 against v2.1.287, that exact line returns `TMPDIR` set and 5
  processes: the chain now runs **inside**. The hole closed somewhere between
  those two versions. Upstream documents neither the hole nor its closing, so
  the list stays at three out of prudence and because nothing new asks for an
  entry — not, any longer, because one entry would drag a whole chain out.

  The practical cost arrived the same day, and it is the half that bites. An
  excluded command keeps its exclusion only when Claude runs it **naked**. With
  a probe Makefile that prints `TMPDIR` and counts `/proc` entries, the target
  run bare saw 801 host processes and an empty `TMPDIR`; the same target with
  `> file 2>&1` saw 7 with `TMPDIR` set, and with `| cat` saw 8 — confined,
  both. Quoting a variable assignment changed nothing. So a redirection or a
  pipe is enough to confine the call, which is how a bench target redirected to
  a log file dies with `Read-only file system` against a second repository
  while the same target without the redirection builds its arm. Run `make`
  bare and let the harness capture the output. The mirror image holds too: a
  command run with
  `dangerouslyDisableSandbox` also loses `TMPDIR`, so `"$TMPDIR/body.md"`
  becomes `/body.md` and dies on the read-only root. Use an absolute path to the
  session scratchpad there, never `$TMPDIR`. And the exclusion does not reach
  inside a loop or a `$( )`: `gh` called that way runs in the sandbox and comes
  back anonymous, which looks like a 401 rather than a containment error.

  The escape hatch stays open on purpose, and written rather than inherited.
  Between 2026-09-13 and 2026-09-20, across six projects, it was used 601 times,
  and some 404 of those had a measured cause: network over SSH or HTTPS (the
  keyring is unreachable), `pre-commit`, `uv`, Unix sockets, `systemctl --user`,
  host process inspection, writes to a second repository. Closing it would mean
  excluding eight more commands to keep the work moving, and an exclusion is
  worse than the hatch even now that it no longer drags the whole chain out: it
  holds for every later use of that command and leaves no trace, while the
  hatch is per command and shows up in the transcript.

  Three cases go out on the first try, because they always end up outside and
  run no third-party code; the global instruction file
  (`claude/.claude/AGENTS.md`) is where the agent reads them. Git network
  against an SSH remote (no DNS or route to port 22 inside). A call that
  contains only `gh`, with no pipe or redirect, since the hatch covers the
  whole call: `gh` is already in `excludedCommands`, so that opens nothing new;
  measured on 2026-10-09, a bare `gh pr create` with a multi-line `--body` ran
  inside and failed with `x509: OSStatus -26276`, a certificate error rather
  than the anonymous 401 described above. And a `git checkout`, `switch`,
  `rebase`, `merge` or `pull` in this checkout whose change touches
  `claude/.claude/`: the sandbox sees those paths through `~/.claude/`, which it
  write-protects, and on 2026-10-09 a `git rebase` inside the box wrote half of
  `origin/main`, stopped at `claude/.claude/agents/*.md` and left the tree in
  an intermediate state. That case holds only while this repo has no git
  hooks (no `.pre-commit-config.yaml`, `hooksPath` or post-checkout/post-merge
  hook); adding one would run it unconfined, and the case leaves the list. Trying those inside first protects nothing and costs a
  call, tokens and, in the third case, a broken tree. Everything else, including
  `pre-commit`, `uv`, sockets and any other write under `~/.claude/`, still
  tries inside first and leaves only on evidence: third-party code and the
  settings that hold the sandbox up keep their confined first attempt. A new
  case joins the list only with its measurement.

  `filesystem.allowWrite` is the other way to let a tool through, and it is
  narrower than the hatch — but only for a cache that holds data. The
  pre-commit and uv caches were measured as the largest single cause (~110 of
  those exits) and rejected on 2026-09-25 anyway: `~/.cache/pre-commit` holds
  the virtualenv of every hook that `git commit` then runs outside the box,
  `~/.cache/uv` holds the project environments uv links into, and
  `~/.local/share/uv` holds the interpreters and tools that `~/.local/bin`
  points at. Granting any of them lets a confined command leave code behind
  that later runs unconfined, and it survives the session. So those commands
  keep using the hatch, which at least leaves a trace. The rule the harness
  now enforces: `allowWrite` grants a cache of data, never a directory whose
  contents get executed from outside. And on Linux the sandbox mounts concrete
  paths and silently drops any entry containing a wildcard, so what is there
  has to be literal.

  Network egress is the third surface, and until 2026-09-28 it was not confined
  at all. Measured that day against v2.1.274, from inside the box: `curl`
  reached example.org, ipinfo.io, pypi.org, httpbin.org and www.wikipedia.org,
  all 200, with the command still confined — 5 processes visible and `TMPDIR`
  set, so it was not escaping. Without `allowedDomains` there is simply nothing
  to filter against. `sandbox.network.allowedDomains` now carries eight hosts
  (`api.anthropic.com`, `registry.npmjs.org`, `github.com`, `api.github.com`,
  `codeload.github.com`, `objects.githubusercontent.com`,
  `gitlab.semantiqa.dev`, `plane.derivasoftware.dev`) with
  `strictAllowlist: true`. Entries carry no port: the other seven have none,
  egress is an HTTP/HTTPS proxy, and 443 is the only port it reaches. The keys nest under
  `sandbox.network`; written flat under `sandbox` they stay in the file and do
  nothing, so the harness rejects that shape. `false` would be no posture at all
  here: an unlisted host would prompt, and under `bypassPermissions` that prompt
  approves itself.

  Measured the same day with the list in place, in isolated headless sessions
  (`make` is excluded, `--settings` pointed at a separate file, this machine
  untouched): `github.com` returns 200 and `example.org` dies with `curl: (56)
  CONNECT tunnel failed, response 403`. Without the block both return 200, which
  is what rules out the session's own proxy — the list is doing the filtering.
  The `curl` error does not say which host fell; the notice the agent gets does,
  `deny network-outbound example.org:443 (host is not on the allow list)`, and
  that is where the recorded entry comes from. A local server is unaffected:
  with the list on and `allowLocalBinding` untouched, `python3 -m http.server`
  binds on 127.0.0.1 and is reachable from inside, 200.

  So `true` bites `curl`, `npm`, `git`, `uv` and `pip` run directly. It does not
  reach the three excluded commands — they run outside the box and therefore
  outside the list, so `api.github.com` is not what makes `gh` work — nor
  in-process tools such as WebFetch, which are not sandboxed at all and under
  `bypassPermissions` are not gated by permissions either. A domain does not
  cover its subdomains, which is why the GitHub hosts are listed one by one;
  `objects.githubusercontent.com` is a separate registrable domain, not a
  `github.com` subdomain, and `raw.githubusercontent.com` is deliberately absent
  until something needs it. Two entries did not come from a denial:
  `gitlab.semantiqa.dev`, the self-hosted GitLab, added on request on
  2026-09-29, and `plane.derivasoftware.dev`, the self-hosted Plane, added on
  request on 2026-10-02 — both ahead of the work that needs them, and both
  recorded that way rather than dressed up as a measurement. Anything else
  added later comes from
  a real denial, recorded with the command that caused it — not from the hatch,
  which is the wrong answer here because it drops filesystem confinement along
  with the network one, so a host-named failure would cost more than it fixes.
  The doc reaches a machine through `make stow` but the setting only through
  `make sync-claude-settings`; run it, or the paragraph above describes a
  posture the machine does not have.

  One failure looks like the list and is not. `git` over SSH fails inside the box
  with `ssh: Could not resolve hostname github.com: Temporary failure in name
  resolution` and no violation block — measured on 2026-09-28 with the list and
  without it, identically. Egress is an HTTP/HTTPS proxy, so port 22 has neither
  DNS nor a route, and `github.com` sitting on the list changes nothing. That is
  the measured reason network over SSH goes through the hatch, and it predates
  the list. The tell is the shape: a denial by the list always carries a
  `<sandbox_violations>` block naming `host:port`. No block means a different
  problem, so do not answer it by adding a domain.

  What the list still allows is deliberate and worth naming, in both
  directions. Inbound, `registry.npmjs.org`, `codeload.github.com`,
  `objects.githubusercontent.com` and `gitlab.semantiqa.dev` let a confined
  command pull code into the working directory — install scripts, repo archives,
  release assets — that later runs unconfined. That is the same shape as the
  `allowWrite` cases rejected above, reached by a different route. Outbound,
  `github.com`, `api.github.com`, `gitlab.semantiqa.dev` and
  `plane.derivasoftware.dev` are write
  destinations: a confined command that reaches a token in the environment —
  `~/.netrc`, `~/.gitconfig`, an exported variable, none of which the read deny
  list covers — can `git push` or call the REST API. That is not new with the
  self-hosted entry; the two GitHub hosts have always had it, and it went
  unwritten until 2026-09-29. Both are accepted because these are the hosts the
  repo's own tooling is built on. The containment the list buys is over
  everywhere else, not over these.

  The sandbox failures this section describes share a shape: the cause is
  written here, but the agent meets only the error and reads it as something
  else. So a
  `PostToolUseFailure` hook on Bash (`explain-sandbox-failure.sh`) recognises
  the measured signatures — a nested `claude` with `Not logged in` or
  `authentication_failed`, `ssh: Could not resolve hostname`, a read-only
  error after a redirected or piped `make` (or any other write outside the
  allowed paths), and `x509`/401 from a `gh` that ran inside the box — and
  hands the agent the cause and the right exit at that moment. It matches the
  English and the Spanish locale, emits fixed text only (nothing from the
  command or its stderr reaches the context), and never blocks or reruns. It
  stays silent when the command already ran with `dangerouslyDisableSandbox`,
  where the same error has a real cause, and it never suggests the hatch on a
  signature that a third-party command could print to steer it out of the box:
  the SSH advice needs `git` or `ssh` in the command, and the generic
  read-only advice points at the writable paths instead.
  `scripts/test-flow-hooks.sh` covers each signature and the silent cases.

  Two known breaks, measured on 2026-09-13. A nested `claude -p` fails with "Not
  logged in", because our own `Read(~/.claude/.credentials.json)` deny rule is
  merged into the sandbox's read policy — so run the headless harnesses through
  their `make` targets, which are excluded, not by calling the script directly.
  It costs half an hour every time it is forgotten, because the run dies in
  73 ms with `error: "authentication_failed"` and reads as an account problem
  rather than a containment one. One command tells them apart: `ls -lL` on the
  credential the harness symlinks into the arm's config dir. Inside the box it
  resolves to a character device (`crw-rw-rw- 1 nobody nogroup 1, 3`), the
  nested session reads an empty file and concludes there is no session.
  And `sandbox.filesystem.denyRead` is not duplicated in the template on
  purpose: the `permissions.deny` Read rules are merged into it by the runtime.

  A third, seen on 2026-09-14 in `deriva/traza` and documented upstream. To hold
  a write denial on a protected file that does not exist yet — `.mcp.json` in
  the working directory and every directory above it, `.claude/settings*.json`,
  shell startup files, `.gitconfig` — the sandbox creates a 0-byte read-only
  placeholder while each command runs and removes it afterwards. A session
  killed before that cleanup (SIGKILL, a pane closed hard) leaves it on disk. An
  empty `.mcp.json` fails with "MCP config is not a valid JSON", and one in a
  parent directory is read by every session opened below it; an empty
  `.claude/settings.local.json` makes "Yes, and don't ask again" fail to save.
  `claude doctor` lists them (v2.1.257 and later). Delete them with `rm` outside
  the sandbox while no other session runs in that folder; `/sandbox` cannot
  help, because these paths are a fixed list that `allowWrite` does not open.
  Inside the sandbox the same paths show as `/dev/null` character devices even
  when nothing is on disk, so check from outside before deleting anything.

The personas encode the delegation contract (when to fire which subagent) so the
flow runs without manual agent-switching — the recurring reason the old
ten-agent setup went unused. Keep this 2 + 7 shape in sync across
`claude/.claude/{output-styles,agents}/`, `opencode/.config/opencode/agents/`
and `codex/.codex/AGENTS.md`.

### Continuous review with scribe

In Claude Code, `scribe` runs as a watcher: drive `/loop` at a dynamic interval over `mesh-review project --pending <doc>`. Each iteration either finds work — and the full Batching → Fan-out → Apply cycle runs — or finds nothing and doubles the interval (ceiling: 10 minutes).

`project --pending` returns the actionable subset of open threads: a thread is pending while its last non-retracted message is not from an AI author (initial pass, human iteration), or when a `thread.assigned` event is more recent than that last AI message. An AI reply without a commit discharges a thread the same way a fix does; the human reactivates it by replying or re-assigning. The full `project` output (all open threads) is unchanged. The CLI lives at `agents/.agents/skills/doc-review/bin/mesh-review.mjs`; the `scribe` output style (`claude/.claude/output-styles/scribe.md`, section "Modo vigilante") describes the cycle in detail.

**OpenCode and Codex** have no `/loop` equivalent. Run `mesh-review project --pending <doc>` manually at the start of each session and after each human save. Full parity with the Claude `/loop` watcher does not exist for these tools — this is intentional, consistent with the parity table below.

## Three-agent parity

This repo aims for functional parity between OpenCode, Claude Code and Codex so the user can switch between them in the same project without changing their workflow. Codex cannot mirror OpenCode's agent files directly, so it carries the same workflow vocabulary in `codex/.codex/AGENTS.md`.

| Concern | OpenCode | Claude Code | Codex |
|---|---|---|---|
| Memory file | reads `AGENTS.md` directly | reads `CLAUDE.md` (project and global `~/.claude/CLAUDE.md`), each a stub importing `AGENTS.md` via `@AGENTS.md` | reads `~/.codex/AGENTS.md` plus project `AGENTS.md` |
| Skills | `~/.agents/skills/` | `~/.claude/skills/` symlinked to `~/.agents/skills/` | shared skills referenced from `~/.agents/skills/` and surfaced through Codex skill discovery |
| Personas (primary) | `maker`, `scribe` as `mode: primary` agents, switched with the native selector | `maker`, `scribe` as output styles in `~/.claude/output-styles/`, configured via `outputStyle` in `settings.json` (default `maker`) | `maker`, `scribe` workflow modes in `codex/.codex/AGENTS.md` |
| Subagents | `~/.config/opencode/agents/` (7 `subagent`: build, plan, review, security, editor, maths, reviser) | `~/.claude/agents/` (7, same names and roles) | helper passes in `codex/.codex/AGENTS.md`, not separate agent files |
| Custom commands | 5 commands: `/setup`, `/super-git`, `/checkpoint`, `/check-last`, `/wait-for-user` | `/setup`, `/super-git` (rest deferred) | natural-language command equivalents in `codex/.codex/AGENTS.md` |
| MCP | `~/.config/opencode/opencode.json` | declared in `claude/.claude/mcp/` reference + `~/.claude.json` | `[mcp_servers.*]` in `codex/.codex/config.toml` |
| Per-agent temperature | yes | not exposed — compensated in system prompts | not exposed — use model reasoning effort and workflow instructions |
| Per-agent bash granularity | yes (e.g. `npm audit*`) | tools on/off per agent; within agents with Bash, sub-restrictions are by judgment (agent instructions), not enforced by the permission system | sandbox, trust levels and approval prompts; no OpenCode permission frontmatter |
| Destructive-git guardrail | per-agent bash permission frontmatter | `PreToolUse` hook → `~/.claude/hooks/block-dangerous-git.sh` (blocks `reset --hard`, `clean -f`, `branch -D`, `checkout/restore .`, force-push, and any push whose target is the default branch; allows a normal push of a work branch) | sandbox + approval prompts gate destructive commands |
| Context counter | built-in context indicator in the TUI | custom `statusLine` → `~/.claude/statusline.sh` (modelo · persona activa · barra de contexto · rama · coste, paleta dotmesh) | built-in token/context indicator in the TUI |

## Conventions to respect

- **Defensive, idempotent shell scripts.** `scripts/backup-current-config.sh` is the model: `set -e`, `mkdir -p`, gated `[ -e ]` checks, no destructive defaults.
- **No secrets in the repo.** Tokens and credentials are loaded out-of-band; see `docs/SECRETS.md`. MCP servers receive secrets via environment variables, not via committed config.
- **No LLM authorship in Git metadata.** Branch names, commit messages and
  trailers must describe the human intent and repository change, not the AI tool
  that helped. Do not add `Co-authored-by`, `Author`, `Signed-off-by`,
  `Generated-by`, branch slugs, or similar attribution for Codex, Claude,
  OpenCode, Copilot, ChatGPT or any other LLM/agent unless the user explicitly
  asks for that exact attribution.
- **Autonomous Git flow.** `/super-git` means the agent should manage the
  non-destructive Git lifecycle end to end: fetch, fast-forward when safe,
  branch naming, incremental semantic commits, verification, push and PR
  creation. Prefer branch-first, slice-by-slice work over after-the-fact sorting
  of a large dirty worktree. If the pending diff is already tangled, split it
  only where the boundaries are clear and ask before staging ambiguous hunks. It
  does not permit force-push, destructive resets/cleans, discarding work, staging
  secrets, pushing to the default branch, or changing Git identity without
  explicit user confirmation.
- **Don't run destructive Stow/Git operations without being asked.** `unstow`, `restow`, `clean`, `git reset --hard`, etc. all touch live user state.
- **README and most docs are in Spanish (peninsular).** Match the existing language when editing user-facing prose.
- **Theme colours start from `docs/DESIGN.md`.** The dotmesh visual language (palette, type, syntax map) is the single source of truth for the VS Code theme, Ghostty theme, Starship palette, delta/Git colours and the GNOME desktop retint. Change colours there first, then propagate; keep the surfaces in sync.

## AI workspace artifacts policy

Enforced by this file and `.gitignore`. **dotmesh deliberately ignores its entire `.ai/` tree** — it versions none of these artifacts; the per-project policy below is what `/setup` seeds into *other* repos, not a description of dotmesh itself:

- Do **not** create `SPEC.md`, `PLAN.md`, `TODO.md`, `NOTES.md`, `CHECKPOINT.md` at the repo root unless the user explicitly asks.
- Default behavior: work in conversation. Only persist artifacts when the user asks, the task is long, or context loss is a real risk.
- Persistent planning goes in `.ai/tasks/YYYY-MM-DD-slug/{spec.md,plan.md}`.
- Throwaway scratch goes in `.ai/tmp/`.
- Policy for repos initialized by `/setup`: ignore `.ai/tmp/` by default; `.ai/tasks/` is not globally ignored — each project decides whether to version it. (dotmesh itself opts out and ignores all of `.ai/`, per the note above.)
