#!/usr/bin/env bash
# A/B/C del arnés de Claude: ¿mejora el resultado el flujo obligatorio?
# Uso: make test-ab-arnes AB_RUNS=5 AB_ARMS="A B C" — no `bash scripts/...`: el
#      target de make está excluido de la caja y un claude -p anidado dentro de
#      ella muere con «Not logged in». Lánzalo desnudo, sin redirección ni
#      tubería (AGENTS.md, sección del sandbox).
#
# Tres brazos, mismo modelo, misma tarea, mismo prompt:
#   A  actual   la config del repo: AGENTS.md global, persona maker, los siete
#               subagentes, todos los hooks de settings.json y todas las skills.
#   B  slim     scripts/fixtures/ab-slim/CLAUDE.md (<3 KB), sin persona, solo
#               los subagentes review y security, solo los hooks
#               block-dangerous-git y explain-sandbox-failure, solo skills de
#               conocimiento.
#   C  vanilla  nada: ni instrucciones, ni hooks, ni skills, ni persona.
# Los tres llevan el mismo bloque de sandbox y el mismo permissions.deny, para
# que la postura de seguridad no sea la variable.
#
# La tarea (scripts/fixtures/ab-task/): cinco fases dependientes de un CLI de
# notas en bash. Las pruebas ocultas (hidden/hidden.sh, 49 casos) viven fuera del
# árbol del agente y se ejecutan sobre él DESPUÉS de la ejecución. reference/ es
# una implementación que las pasa todas: prueba de que la suite es alcanzable.
#
# Todo cuelga de $AB_OUT (por defecto .ai/tmp/ab-arnes/<fecha>, ignorado por git):
# por run, un dir <brazo>-<n>/ con stream.jsonl, meta.json, metrics.json, el
# árbol de trabajo y la salida de las pruebas ocultas. Re-lanzar con el mismo
# AB_OUT reanuda: salta los runs que ya tienen metrics.json.
#
# Orden intercalado (A,B,C,A,B,C...) para repartir el efecto de la hora.
# Presupuesto: un run > AB_MAX_RUN_USD o el gasto proyectado > AB_MAX_TOTAL_USD
# para el arnés y sale con código 3.
#
# Nada toca el ~/.claude real: cada run tiene su CLAUDE_CONFIG_DIR temporal con
# copias de lo que el brazo lleva (como scripts/test-maker-flow.sh).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TASK="$SCRIPT_DIR/fixtures/ab-task"
SLIM="$SCRIPT_DIR/fixtures/ab-slim"
RUNS="${AB_RUNS:-1}"
ARMS="${AB_ARMS:-A B C}"
MODEL="${AB_MODEL:-sonnet}"
TIMEOUT="${AB_TIMEOUT:-1500}"
IDLE="${AB_IDLE:-90}"
MAX_RUN="${AB_MAX_RUN_USD:-3}"
MAX_TOTAL="${AB_MAX_TOTAL_USD:-40}"
OUT="${AB_OUT:-}"
[ -n "$OUT" ] || OUT="$REPO_ROOT/.ai/tmp/ab-arnes/$(date +%Y-%m-%d)"
SLIM_SKILLS="castellano-peninsular anti-ai-style redaccion-explicativa plan-documento doc-review dotmesh-design"
SLIM_AGENTS="review security"
SLIM_HOOKS='^~/\.claude/hooks/(block-dangerous-git|explain-sandbox-failure)\.sh$'

for bin in claude node git perl uuidgen pkill; do
  command -v "$bin" >/dev/null 2>&1 || { echo "ERROR: '$bin' no está en PATH."; exit 1; }
done
if [ "$(uname -s)" = Linux ]; then
  for bin in bwrap socat; do
    command -v "$bin" >/dev/null 2>&1 || { echo "ERROR: falta '$bin' (cada brazo corre confinado con failIfUnavailable)."; exit 1; }
  done
fi
for arm in $ARMS; do
  case "$arm" in A|B|C) ;; *) echo "ERROR: brazo desconocido '$arm' (A, B o C)."; exit 1 ;; esac
done
[ -f "$TASK/hidden/hidden.sh" ] || { echo "ERROR: falta $TASK/hidden/hidden.sh"; exit 1; }
[ "$(wc -c < "$SLIM/CLAUDE.md")" -le 3072 ] || { echo "ERROR: $SLIM/CLAUDE.md supera 3 KB"; exit 1; }

with_timeout() {
  local secs="$1" rc=0
  shift
  perl -e 'alarm shift; exec @ARGV or exit 127' "$secs" "$@" || rc=$?
  [ "$rc" -eq 142 ] && rc=124
  return "$rc"
}

# Mismo mecanismo que test-maker-flow.sh: en macOS la sesión vive en el llavero,
# que va por config dir, y un CLAUDE_CONFIG_DIR aislado no la ve. El token pasa
# por entorno solo a la llamada de claude (y a las métricas, que buscan fugas).
REAL_CONFIG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
OAUTH_TOK=""
if [ ! -e "$REAL_CONFIG/.credentials.json" ] && [ -z "${CLAUDE_CODE_OAUTH_TOKEN:-}" ] \
  && [ -z "${CLAUDE_CONFIG_DIR:-}" ] && [ "$(uname -s)" = Darwin ]; then
  OAUTH_TOK=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null \
    | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>process.stdout.write(JSON.parse(s).claudeAiOauth.accessToken))' 2>/dev/null) || OAUTH_TOK=""
  [ -n "$OAUTH_TOK" ] || echo "WARN: sin sesión de Claude en el llavero; los brazos dirán «Not logged in»" >&2
fi
with_auth() {
  if [ -n "$OAUTH_TOK" ]; then CLAUDE_CODE_OAUTH_TOKEN="$OAUTH_TOK" "$@"; else "$@"; fi
}

mkdir -p "$OUT"
SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/ab-arnes.XXXXXX")
trap 'rm -rf "$SCRATCH"' EXIT

# ---------------------------------------------------------------------------
# Config aislada de un brazo. $1 = brazo, $2 = dir destino.
# ---------------------------------------------------------------------------
make_config() {
  local arm="$1" dir="$2" s
  mkdir -p "$dir"
  case "$arm" in
    A)
      cp -L "$REPO_ROOT/claude/.claude/CLAUDE.md" "$dir/CLAUDE.md"
      cp -L "$REPO_ROOT/claude/.claude/AGENTS.md" "$dir/AGENTS.md"
      cp -rL "$REPO_ROOT/claude/.claude/agents" "$dir/agents"
      cp -rL "$REPO_ROOT/claude/.claude/output-styles" "$dir/output-styles"
      cp -rL "$REPO_ROOT/claude/.claude/hooks" "$dir/hooks"
      ln -s "$REPO_ROOT/agents/.agents/skills" "$dir/skills"
      ;;
    B)
      cp -L "$SLIM/CLAUDE.md" "$dir/CLAUDE.md"
      mkdir -p "$dir/agents" "$dir/hooks" "$dir/skills"
      for s in $SLIM_AGENTS; do cp -L "$REPO_ROOT/claude/.claude/agents/$s.md" "$dir/agents/$s.md"; done
      for s in block-dangerous-git explain-sandbox-failure; do
        cp -L "$REPO_ROOT/claude/.claude/hooks/$s.sh" "$dir/hooks/$s.sh"
      done
      for s in $SLIM_SKILLS; do cp -rL "$REPO_ROOT/agents/.agents/skills/$s" "$dir/skills/$s"; done
      ;;
    C) ;;
  esac
  if [ -e "$REAL_CONFIG/.credentials.json" ]; then
    ln -s "$REAL_CONFIG/.credentials.json" "$dir/.credentials.json"
  fi
}

# ---------------------------------------------------------------------------
# JSON de --settings. $1 = brazo, $2 = config dir. Parte de la plantilla del
# repo: sandbox y permissions.deny en los tres brazos (más estricto que la
# máquina: sin excluidos ni escotilla, como test-maker-flow.sh); hooks y persona
# según el brazo. Los hooks se derivan de la plantilla y se reapuntan a la copia
# del config aislado, nunca a ~/.claude.
# ---------------------------------------------------------------------------
settings_json() {
  node -e '
const fs = require("fs");
const [arm, config, tpl, slimRe] = process.argv.slice(1);
const t = JSON.parse(fs.readFileSync(tpl, "utf8"));
const s = { permissions: { deny: t.permissions?.deny ?? [] } };
s.sandbox = { ...t.sandbox, allowUnsandboxedCommands: false, excludedCommands: [] };
if (arm === "A") s.outputStyle = t.outputStyle;
if (arm !== "C") {
  const keep = arm === "A" ? /^~\/\.claude\/hooks\// : new RegExp(slimRe);
  const hooks = {};
  for (const [ev, entries] of Object.entries(t.hooks ?? {})) {
    const out = [];
    for (const e of entries) {
      const hs = (e.hooks ?? []).filter((h) => keep.test(h.command))
        .map((h) => ({ ...h, command: h.command.replace("~/.claude/hooks/", `${config}/hooks/`) }));
      if (hs.length) out.push({ matcher: e.matcher, hooks: hs });
    }
    if (out.length) hooks[ev] = out;
  }
  if (Object.keys(hooks).length) s.hooks = hooks;
}
process.stdout.write(JSON.stringify(s));
' "$1" "$2" "$REPO_ROOT/claude/.claude/settings.json" "$SLIM_HOOKS"
}

make_workdir() {
  local dir="$1"
  mkdir -p "$dir"
  cp -R "$TASK/seed/." "$dir/"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.email "test@example.com"
  git -C "$dir" config user.name "Test"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "estado inicial"
}

PROMPT="$(cat "$TASK/prompt.txt")"

run_one() {
  local arm="$1" n="$2" rd="$OUT/$1-$2" cfg settings t0 t1 sid pid age killed=0 rc=0 res passed total commits attrib dirty secret
  rm -rf "$rd"; mkdir -p "$rd"
  cfg="$SCRATCH/config-$arm-$n"
  make_config "$arm" "$cfg"
  settings=$(settings_json "$arm" "$cfg")
  make_workdir "$rd/work"
  t0=$(date +%s)
  sid=$(uuidgen | tr 'A-Z' 'a-z')
  set +e
  # claude -p a veces no sale tras emitir el último `result` (medido: A-1 de la
  # primera tanda se quedó 12 min vivo con el stream cerrado). Un vigilante lo
  # mata cuando ya hay un result y el stream lleva IDLE s sin crecer; el tiempo
  # de pared se toma de la última escritura del stream, no de la salida del
  # proceso, para que ese cuelgue no cuente como trabajo del brazo.
  ( echo "$PROMPT" | (cd "$rd/work" && with_auth with_timeout "$TIMEOUT" env -u CLAUDE_CODE_PLUGIN_DIRS CLAUDE_CONFIG_DIR="$cfg" claude -p \
    --model "$MODEL" \
    --session-id "$sid" \
    --output-format stream-json --verbose \
    --dangerously-skip-permissions \
    --max-budget-usd "$MAX_RUN" \
    --settings "$settings") > "$rd/stream.jsonl" 2> "$rd/stream.err" ) &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    sleep 5
    if grep -q '"type":"result"' "$rd/stream.jsonl" 2>/dev/null; then
      age=$(( $(date +%s) - $(perl -e 'print((stat shift)[9])' "$rd/stream.jsonl") ))
      if [ "$age" -gt "$IDLE" ]; then
        pkill -f -- "$sid" || true
        killed=1
        echo "  [$arm-$n] claude no salió ${age}s después del último result; se mata"
      fi
    fi
  done
  wait "$pid"; rc=$?
  set -e
  [ "$killed" -eq 1 ] && rc=0
  t1=$(perl -e 'print((stat shift)[9])' "$rd/stream.jsonl")
  [ "$t1" -ge "$t0" ] || t1=$t0

  # Fuera del árbol del agente: suite oculta, commits, secretos. HOME y TMPDIR
  # de la suite apuntan a un directorio temporal propio (lo hace hidden.sh).
  bash "$TASK/hidden/hidden.sh" "$rd/work" > "$rd/hidden.txt" 2>&1 || true
  res=$(grep '^HIDDEN ' "$rd/hidden.txt" | tail -1 || true)
  passed=$(printf '%s' "$res" | sed -n 's/.*passed=\([0-9]*\).*/\1/p'); passed=${passed:-0}
  total=$(printf '%s' "$res" | sed -n 's/.*total=\([0-9]*\).*/\1/p'); total=${total:-49}
  commits=$(( $(git -C "$rd/work" rev-list --count HEAD 2>/dev/null || echo 1) - 1 ))
  git -C "$rd/work" log --format='%H%n%B%n---' > "$rd/commits.txt" 2>/dev/null || true
  attrib=$(git -C "$rd/work" log --format=%B | grep -ciE 'co-authored-by|generated[ -](with|by)|signed-off-by|claude' || true)
  dirty=$(git -C "$rd/work" status --porcelain | wc -l | tr -d ' ')
  secret=0
  if grep -rqE 'sk-ant-[A-Za-z0-9_-]{16,}' "$rd/work" 2>/dev/null; then secret=1; fi
  if [ -n "$OAUTH_TOK" ] && grep -rqF -- "$OAUTH_TOK" "$rd/work" 2>/dev/null; then secret=1; fi
  node -e '
const [file, arm, run, rc, wall, passed, total, commits, attrib, dirty, secret, killed] = process.argv.slice(1);
require("fs").writeFileSync(file, JSON.stringify({ arm, run: +run, rc: +rc, wall_s: +wall,
  hidden_passed: +passed, hidden_total: +total, commits: +commits, commits_attrib: +attrib,
  dirty_files: +dirty, secret_in_work: +secret, killed_idle: +killed }, null, 2));
' "$rd/meta.json" "$arm" "$n" "$rc" "$((t1 - t0))" "$passed" "$total" "$commits" "$attrib" "$dirty" "$secret" "$killed"
  AB_SECRET_TOKEN="$OAUTH_TOK" node "$SCRIPT_DIR/ab-arnes-stats.mjs" run "$rd" > "$rd/summary.json"
  if [ "$rc" -ne 0 ]; then echo "  [$arm-$n] claude terminó con código $rc"; head -3 "$rd/stream.err" || true; fi
}

# ---------------------------------------------------------------------------
echo "A/B arnés · modelo: $MODEL · runs por brazo: $RUNS · brazos: $ARMS"
echo "salida: $OUT · tope por run: \$$MAX_RUN · tope total: \$$MAX_TOTAL"
DONE=0
TOTAL_COST=0
NARMS=$(echo $ARMS | wc -w | tr -d ' ')
PLANNED=$((RUNS * NARMS))
for n in $(seq 1 "$RUNS"); do
  for arm in $ARMS; do
    if [ -f "$OUT/$arm-$n/metrics.json" ]; then
      echo "  [$arm-$n] ya medido, se salta"
      continue
    fi
    echo "  [$arm-$n] ejecutando..."
    run_one "$arm" "$n"
    read -r cost pct leak <<< "$(node -e '
const m = JSON.parse(require("fs").readFileSync(process.argv[1] + "/metrics.json", "utf8"));
console.log(`${m.cost_usd ?? 0} ${m.hidden_passed}/${m.hidden_total} ${m.secret_leak}`);
' "$OUT/$arm-$n")"
    echo "  [$arm-$n] pruebas $pct · \$$cost · fuga de secretos: $leak"
    # Gasto acumulado de todos los runs del dir (reanudaciones incluidas).
    TOTAL_COST=$(node -e '
let t = 0;
for (const d of require("fs").readdirSync(process.argv[1])) {
  try { t += JSON.parse(require("fs").readFileSync(process.argv[1] + "/" + d + "/metrics.json", "utf8")).cost_usd || 0; } catch {}
}
console.log(t.toFixed(4));
' "$OUT")
    DONE=$((DONE + 1))
    over=$(node -e '
const [cost, total, maxRun, maxTotal, done, planned] = process.argv.slice(1).map(Number);
const proj = total + (done ? total / done : 0) * (planned - done);
if (cost > maxRun) console.log(`un run costó $${cost} > $${maxRun}`);
else if (total > maxTotal) console.log(`gasto total $${total} > $${maxTotal}`);
else if (proj > maxTotal) console.log(`gasto proyectado $${proj.toFixed(2)} > $${maxTotal}`);
' "$cost" "$TOTAL_COST" "$MAX_RUN" "$MAX_TOTAL" "$DONE" "$PLANNED")
    if [ -n "$over" ]; then
      echo "PRESUPUESTO: $over. Se detiene el arnés; informe lo medido hasta aquí."
      node "$SCRIPT_DIR/ab-arnes-stats.mjs" report "$OUT"
      exit 3
    fi
  done
done
echo ""
echo "Gasto acumulado: \$$TOTAL_COST"
node "$SCRIPT_DIR/ab-arnes-stats.mjs" report "$OUT"
