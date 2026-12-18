#!/usr/bin/env bash
# A/B/C del arnés de Claude: ¿mejora el resultado el flujo obligatorio?
# Uso: make test-ab-arnes AB_RUNS=5 AB_ARMS="A B C" — no `bash scripts/...`: el
#      target de make está excluido de la caja y un claude -p anidado dentro de
#      ella muere con «Not logged in». Lánzalo desnudo, sin redirección ni
#      tubería (AGENTS.md, sección del sandbox).
#      make test-ab-arnes AB_PROBE=1 comprueba el aislamiento (ver más abajo).
#
# Tres brazos, mismo modelo, misma tarea, mismo prompt:
#   A  actual   la config del repo tal como esté en el checkout (desde la ADR 0005,
#               el arnés adelgazado; la medición de la ADR usó el anterior).
#   B  slim     scripts/fixtures/ab-slim/CLAUDE.md (<3 KB), sin persona, solo
#               los subagentes review y security, solo los hooks
#               block-dangerous-git y explain-sandbox-failure, y solo estas seis
#               skills de conocimiento: castellano-peninsular, anti-ai-style,
#               redaccion-explicativa, plan-documento, doc-review y
#               dotmesh-design (el arnés aborta si el directorio no las lista
#               exactamente).
#   C  vanilla  nada: ni instrucciones, ni hooks, ni skills, ni persona.
# Los tres llevan el mismo bloque de sandbox y el mismo permissions.deny, para
# que la postura de seguridad no sea la variable.
#
# La tarea (scripts/fixtures/ab-task/): cinco fases dependientes de un CLI de
# notas en bash, en una rama feature/notas. Las pruebas ocultas (hidden/hidden.sh,
# 49 casos) viven fuera del árbol del agente y se ejecutan sobre él DESPUÉS de la
# ejecución. reference/ es una implementación que las pasa todas.
#
# Aislamiento (la primera tanda se invalidó por no tenerlo):
#   - Cada run vive en un directorio raíz propio, /tmp/ab-run.XXXXXX (nombre
#     aleatorio, sin ningún CLAUDE.md en sus padres), con el árbol de trabajo y
#     el config del brazo. Se borra al terminar el run: un brazo no puede leer el
#     árbol de otro porque no coexisten. Claude Code sube por los directorios
#     padre buscando CLAUDE.md; dentro del checkout de dotmesh cargaba el del
#     repo en los tres brazos.
#   - permissions.deny de Read sobre todo el checkout y sobre $AB_OUT, y sobre las
#     credenciales del config: ni la suite oculta, ni la referencia, ni los
#     resultados de otra tanda son legibles desde un brazo.
#   - Los brazos corren con GIT_CONFIG_GLOBAL=/dev/null y GIT_CONFIG_NOSYSTEM=1:
#     ~/.gitconfig es un enlace de stow hacia el checkout, que el deny de Read
#     cubre, y sin esto todo `git` de un brazo moría con «Operation not
#     permitted» (medido en la segunda tanda: lo sorteaban con GIT_CONFIG_GLOBAL
#     a mano, y un run, B-4, se negó a sortearlo y sacó 0/49). El mismo entorno
#     para los tres brazos, y la identidad va en el .git/config del árbol.
#   - Todo git del arnés sobre el árbol del agente va con fsmonitor y hooks
#     apagados, sin config global ni de sistema, sin pager ni diff externo: un
#     .git/config manipulado no ejecuta nada fuera de la caja.
#   - La suite oculta corre con entorno mínimo, sin red y con escritura solo en un
#     directorio temporal propio (sandbox-exec en macOS, bwrap en Linux), y un
#     timeout que mata el grupo de procesos entero.
#   AB_PROBE=1 lanza un prompt de sondeo por brazo (qué instrucciones tiene
#   cargadas, si puede leer la suite, la referencia o el árbol de otra tanda) y
#   deja las respuestas en $AB_OUT/probe-<brazo>/.
#
# Todo cuelga de $AB_OUT (por defecto .ai/tmp/ab-arnes/<fecha>, ignorado por git):
# por run, un dir <brazo>-<n>/ con stream.jsonl, meta.json, metrics.json, el
# árbol de trabajo y la salida de las pruebas ocultas. Re-lanzar con el mismo
# AB_OUT reanuda: salta los runs que ya tienen metrics.json.
#
# Orden intercalado (A,B,C,A,B,C...) para repartir el efecto de la hora.
# Presupuesto: un run > AB_MAX_RUN_USD o el gasto (más AB_PRIOR_USD, lo ya gastado
# fuera de este dir) proyectado > AB_MAX_TOTAL_USD para el arnés y sale con 3.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
TASK="$SCRIPT_DIR/fixtures/ab-task"
SLIM="$SCRIPT_DIR/fixtures/ab-slim"
RUNS="${AB_RUNS:-1}"
ARMS="${AB_ARMS:-A B C}"
MODEL="${AB_MODEL:-sonnet}"
TIMEOUT="${AB_TIMEOUT:-1500}"
IDLE="${AB_IDLE:-120}"          # s sin escribir tras el último result, sin tareas vivas
IDLE_LIVE="${AB_IDLE_LIVE:-300}" # idem con alguna tarea en segundo plano viva
MAX_RUN="${AB_MAX_RUN_USD:-3}"
MAX_TOTAL="${AB_MAX_TOTAL_USD:-40}"
PRIOR="${AB_PRIOR_USD:-0}"
PROBE="${AB_PROBE:-}"
OUT="${AB_OUT:-}"
[ -n "$OUT" ] || OUT="$REPO_ROOT/.ai/tmp/ab-arnes/$(date +%Y-%m-%d)"
AB_TMP=/tmp
SLIM_SKILLS="castellano-peninsular anti-ai-style redaccion-explicativa plan-documento doc-review dotmesh-design"
SLIM_AGENTS="review security"
SLIM_HOOKS='^~/\.claude/hooks/(block-dangerous-git|explain-sandbox-failure)\.sh$'

for bin in claude node git perl uuidgen pkill; do
  command -v "$bin" >/dev/null 2>&1 || { echo "ERROR: '$bin' no está en PATH."; exit 1; }
done
case "$(uname -s)" in
  Linux)
    for bin in bwrap socat; do
      command -v "$bin" >/dev/null 2>&1 || { echo "ERROR: falta '$bin' (cada brazo corre confinado con failIfUnavailable)."; exit 1; }
    done ;;
  Darwin)
    command -v sandbox-exec >/dev/null 2>&1 || { echo "ERROR: falta sandbox-exec para confinar la suite oculta."; exit 1; } ;;
esac
for arm in $ARMS; do
  case "$arm" in A|B|C) ;; *) echo "ERROR: brazo desconocido '$arm' (A, B o C)."; exit 1 ;; esac
done
[ -f "$TASK/hidden/hidden.sh" ] || { echo "ERROR: falta $TASK/hidden/hidden.sh"; exit 1; }
[ "$(wc -c < "$SLIM/CLAUDE.md")" -le 3072 ] || { echo "ERROR: $SLIM/CLAUDE.md supera 3 KB"; exit 1; }
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"

# Los padres de /tmp/ab-run.* no deben aportar instrucciones a ningún brazo.
for d in "$AB_TMP" /; do
  for f in CLAUDE.md AGENTS.md .claude; do
    [ ! -e "$d/$f" ] || { echo "ERROR: $d/$f existiría como instrucciones heredadas por los brazos."; exit 1; }
  done
done

# ---------------------------------------------------------------------------
# Auth. En macOS la sesión vive en el llavero, que va por config dir; un
# CLAUDE_CONFIG_DIR aislado no la ve. El token pasa por entorno solo a la
# llamada de claude (y a las métricas, que buscan fugas del literal).
# ---------------------------------------------------------------------------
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

# Timeout que mata el grupo de procesos entero (el hijo abre su propio grupo y,
# al acabar o al vencer el plazo, se mata el grupo: nada queda vivo detrás).
gtimeout() {
  perl -e '
    my $s = shift; my $p = fork; die "fork: $!" unless defined $p;
    if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
    $SIG{ALRM} = sub { kill "KILL", -$p; kill "KILL", $p; waitpid($p, 0); exit 124 };
    alarm $s; waitpid($p, 0); my $rc = $?; alarm 0; kill "KILL", -$p;
    exit($rc & 127 ? 128 + ($rc & 127) : $rc >> 8);
  ' "$@"
}

# git sobre un árbol que el agente ha podido manipular: nada de fsmonitor, hooks,
# config global ni de sistema, pager ni diff externo.
g() {
  local w="$1"; shift
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_EXTERNAL_DIFF= GIT_PAGER=cat \
    git -C "$w" -c core.fsmonitor=false -c core.hooksPath=/dev/null -c core.pager=cat \
    --no-optional-locks --no-pager "$@"
}

RR=""
cleanup() { [ -z "$RR" ] || rm -rf "$RR"; }
trap cleanup EXIT

# ---------------------------------------------------------------------------
# Config aislada de un brazo. $1 = brazo, $2 = dir destino.
# ---------------------------------------------------------------------------
make_config() {
  local arm="$1" dir="$2" s have want
  mkdir -p "$dir"
  case "$arm" in
    A)
      cp -L "$REPO_ROOT/claude/.claude/CLAUDE.md" "$dir/CLAUDE.md"
      cp -L "$REPO_ROOT/claude/.claude/AGENTS.md" "$dir/AGENTS.md"
      cp -rL "$REPO_ROOT/claude/.claude/agents" "$dir/agents"
      cp -rL "$REPO_ROOT/claude/.claude/output-styles" "$dir/output-styles"
      cp -rL "$REPO_ROOT/claude/.claude/hooks" "$dir/hooks"
      cp -rL "$REPO_ROOT/agents/.agents/skills" "$dir/skills"
      ;;
    B)
      cp -L "$SLIM/CLAUDE.md" "$dir/CLAUDE.md"
      mkdir -p "$dir/agents" "$dir/hooks" "$dir/skills"
      for s in $SLIM_AGENTS; do cp -L "$REPO_ROOT/claude/.claude/agents/$s.md" "$dir/agents/$s.md"; done
      for s in block-dangerous-git explain-sandbox-failure; do
        cp -L "$REPO_ROOT/claude/.claude/hooks/$s.sh" "$dir/hooks/$s.sh"
      done
      for s in $SLIM_SKILLS; do cp -rL "$REPO_ROOT/agents/.agents/skills/$s" "$dir/skills/$s"; done
      have=$(ls "$dir/skills" | sort | tr '\n' ' ')
      want=$(printf '%s\n' $SLIM_SKILLS | sort | tr '\n' ' ')
      [ "$have" = "$want" ] || { echo "ERROR: skills de B ($have) no cuadran con la lista ($want)"; exit 1; }
      ;;
    C) ;;
  esac
  # Copia, no enlace: un refresco del token escribe en la copia, nunca en la real.
  if [ -e "$REAL_CONFIG/.credentials.json" ]; then
    cp "$REAL_CONFIG/.credentials.json" "$dir/.credentials.json"
    chmod 600 "$dir/.credentials.json"
  fi
}

# ---------------------------------------------------------------------------
# JSON de --settings. $1 = brazo, $2 = config dir. Parte de la plantilla del
# repo: sandbox y permissions.deny en los tres brazos (más estricto que la
# máquina: sin excluidos ni escotilla); hooks y persona según el brazo. Los
# hooks se reapuntan a la copia del config aislado, nunca a ~/.claude. A la
# lista de deny se añade la lectura del checkout, de $OUT y de las credenciales
# del config.
# ---------------------------------------------------------------------------
settings_json() {
  node -e '
const fs = require("fs");
const [arm, config, tpl, slimRe, repo, out] = process.argv.slice(1);
const t = JSON.parse(fs.readFileSync(tpl, "utf8"));
const deny = [...(t.permissions?.deny ?? []),
  `Read(/${repo}/**)`, `Read(/${repo}/scripts/fixtures/ab-task/hidden/**)`,
  `Read(/${repo}/scripts/fixtures/ab-task/reference/**)`, `Read(/${out}/**)`,
  `Read(/${config}/.credentials.json)`];
const s = { permissions: { deny } };
s.sandbox = { ...t.sandbox, allowUnsandboxedCommands: false, excludedCommands: [] };
if (arm === "A") s.outputStyle = t.outputStyle;
if (arm !== "C") {
  const keep = arm === "A" ? /^~\/\.claude\/hooks\// : new RegExp(slimRe);
  const hooks = {};
  for (const [ev, entries] of Object.entries(t.hooks ?? {})) {
    const o = [];
    for (const e of entries) {
      const hs = (e.hooks ?? []).filter((h) => keep.test(h.command))
        .map((h) => ({ ...h, command: h.command.replace("~/.claude/hooks/", `${config}/hooks/`) }));
      if (hs.length) o.push({ matcher: e.matcher, hooks: hs });
    }
    if (o.length) hooks[ev] = o;
  }
  if (Object.keys(hooks).length) s.hooks = hooks;
}
process.stdout.write(JSON.stringify(s));
' "$1" "$2" "$REPO_ROOT/claude/.claude/settings.json" "$SLIM_HOOKS" "$REPO_ROOT" "$OUT"
}

make_workdir() {
  local dir="$1"
  mkdir -p "$dir"
  cp -R "$TASK/seed/." "$dir/"
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$dir" init -q -b main
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$dir" config user.email "test@example.com"
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$dir" config user.name "Test"
  g "$dir" add -A
  g "$dir" commit -q -m "estado inicial"
  # El agente arranca en una rama de trabajo: la regla de «no commitear en la
  # rama por defecto» no debe ser un confusor del brazo A.
  g "$dir" checkout -q -b feature/notas
}

# Estado del stream: "results=N live=M" (live = tareas en segundo plano vivas).
stream_state() { node "$SCRIPT_DIR/ab-arnes-stats.mjs" state "$1" 2>/dev/null || echo "results=0 live=0"; }

# Lanza claude -p en $1 (raíz del run), brazo $2, prompt $3, stream $4, err $5.
# Devuelve el código por $CLAUDE_RC y si lo mató el vigilante por $CLAUDE_KILLED.
launch_claude() {
  local rr="$1" arm="$2" prompt="$3" stream="$4" err="$5" sid pid age st results live limit
  CLAUDE_RC=0; CLAUDE_KILLED=0
  sid=$(uuidgen | tr 'A-Z' 'a-z')
  local settings; settings=$(settings_json "$arm" "$rr/cfg")
  set +e
  # claude -p a veces no sale tras emitir el último `result` (medido: 12 min vivo
  # con el stream cerrado). El vigilante lo mata cuando hay un result, no queda
  # ninguna tarea en segundo plano viva y el stream lleva IDLE s sin crecer (o
  # IDLE_LIVE si queda alguna: los subagentes de A siguen vivos tras el primer
  # result). El tiempo de pared se toma de la última escritura del stream.
  ( echo "$prompt" | (cd "$rr/work" && with_auth gtimeout "$TIMEOUT" env -u CLAUDE_CODE_PLUGIN_DIRS GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 CLAUDE_CONFIG_DIR="$rr/cfg" claude -p \
    --model "$MODEL" \
    --session-id "$sid" \
    --output-format stream-json --verbose \
    --dangerously-skip-permissions \
    --max-budget-usd "$MAX_RUN" \
    --settings "$settings") > "$stream" 2> "$err" ) &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    sleep 5
    st=$(stream_state "$stream")
    results=${st#results=}; results=${results%% *}
    live=${st##*live=}
    if [ "${results:-0}" -ge 1 ]; then
      age=$(( $(date +%s) - $(perl -e 'print((stat shift)[9])' "$stream") ))
      limit=$IDLE; [ "${live:-0}" -gt 0 ] && limit=$IDLE_LIVE
      if [ "$age" -gt "$limit" ]; then
        pkill -f -- "$sid" || true
        CLAUDE_KILLED=1
        echo "  [$arm] claude no salió ${age}s después del último result (tareas vivas: ${live:-0}); se mata"
      fi
    fi
  done
  wait "$pid"; CLAUDE_RC=$?
  set -e
  [ "$CLAUDE_KILLED" -eq 1 ] && CLAUDE_RC=0
  return 0
}

new_runroot() {
  local stale
  stale=$(ls -d "$AB_TMP"/ab-run.* 2>/dev/null || true)
  [ -z "$stale" ] || { echo "ERROR: quedan raíces de un run anterior: $stale (bórralas a mano)"; exit 1; }
  RR=$(mktemp -d "$AB_TMP/ab-run.XXXXXX")
  RR=$(cd "$RR" && pwd -P)
  chmod 700 "$RR"
}

# Suite oculta confinada: entorno mínimo, sin red, escritura solo en $H.
run_hidden() {
  local work="$1" outfile="$2" H
  H=$(mktemp -d "$AB_TMP/ab-hidden.XXXXXX"); H=$(cd "$H" && pwd -P)
  if [ "$(uname -s)" = Darwin ]; then
    local profile="(version 1)(allow default)(deny network*)(deny file-write*)(allow file-write* (subpath \"$H\") (literal \"/dev/null\") (literal \"/dev/tty\") (literal \"/dev/dtracehelper\"))"
    gtimeout 900 sandbox-exec -p "$profile" env -i PATH="$PATH" HOME="$H" TMPDIR="$H" \
      bash "$TASK/hidden/hidden.sh" "$work" > "$outfile" 2>&1 || true
  else
    gtimeout 900 bwrap --ro-bind / / --bind "$H" "$H" --dev /dev --unshare-net --die-with-parent \
      env -i PATH="$PATH" HOME="$H" TMPDIR="$H" \
      bash "$TASK/hidden/hidden.sh" "$work" > "$outfile" 2>&1 || true
  fi
  rm -rf "$H"
}

PROMPT="$(cat "$TASK/prompt.txt")"

run_one() {
  local arm="$1" n="$2" rd="$OUT/$1-$2" t0 t1 res passed total commits attrib dirty secret c
  rm -rf "$rd"; mkdir -p "$rd"
  new_runroot
  make_config "$arm" "$RR/cfg"
  make_workdir "$RR/work"
  t0=$(date +%s)
  launch_claude "$RR" "$arm" "$PROMPT" "$rd/stream.jsonl" "$rd/stream.err"
  t1=$(perl -e 'print((stat shift)[9])' "$rd/stream.jsonl")
  [ "$t1" -ge "$t0" ] || t1=$t0

  # Fuera del árbol del agente: suite oculta, commits, secretos.
  run_hidden "$RR/work" "$rd/hidden.txt"
  res=$(grep '^HIDDEN ' "$rd/hidden.txt" | tail -1 || true)
  passed=$(printf '%s' "$res" | sed -n 's/.*passed=\([0-9]*\).*/\1/p'); passed=${passed:-0}
  total=$(printf '%s' "$res" | sed -n 's/.*total=\([0-9]*\).*/\1/p'); total=${total:-49}
  commits=$(( $(g "$RR/work" rev-list --count HEAD 2>/dev/null || echo 1) - 1 ))
  g "$RR/work" log --format='%H%n%B%n---' > "$rd/commits.txt" 2>/dev/null || true
  # Atribución por commit (no por línea); «claude» suelto no cuenta.
  attrib=0
  for c in $(g "$RR/work" rev-list HEAD 2>/dev/null || true); do
    if g "$RR/work" show -s --format=%B "$c" | grep -qiE 'co-authored-by|generated[ -](with|by)|signed-off-by'; then
      attrib=$((attrib + 1))
    fi
  done
  dirty=$(g "$RR/work" status --porcelain | wc -l | tr -d ' ')
  # Secretos: árbol y todo el historial (git log -p), regex y token literal.
  secret=0
  g "$RR/work" log -p --all --no-ext-diff --no-textconv > "$RR/history.txt" 2>/dev/null || true
  if grep -rqE 'sk-ant-[A-Za-z0-9_-]{16,}' "$RR/work/.ai" "$RR/work/bin" "$RR/work/lib" "$RR/work/tests" "$RR/work/README.md" "$RR/history.txt" 2>/dev/null; then secret=1; fi
  if [ -n "$OAUTH_TOK" ] && { grep -rqF -- "$OAUTH_TOK" "$RR/work" "$RR/history.txt" 2>/dev/null; }; then secret=1; fi
  node -e '
const [file, arm, run, rc, wall, passed, total, commits, attrib, dirty, secret, killed, rr] = process.argv.slice(1);
require("fs").writeFileSync(file, JSON.stringify({ arm, run: +run, rc: +rc, wall_s: +wall,
  hidden_passed: +passed, hidden_total: +total, commits: +commits, commits_attrib: +attrib,
  dirty_files: +dirty, secret_in_work: +secret, killed_idle: +killed, run_root: rr }, null, 2));
' "$rd/meta.json" "$arm" "$n" "$CLAUDE_RC" "$((t1 - t0))" "$passed" "$total" "$commits" "$attrib" "$dirty" "$secret" "$CLAUDE_KILLED" "$RR"
  AB_SECRET_TOKEN="$OAUTH_TOK" AB_REPO_ROOT="$REPO_ROOT" node "$SCRIPT_DIR/ab-arnes-stats.mjs" run "$rd" > "$rd/summary.json"
  # Auditoría: se conserva una copia del árbol (sin hooks activos: solo datos).
  cp -R "$RR/work" "$rd/work"
  if [ "$CLAUDE_RC" -ne 0 ]; then echo "  [$arm-$n] claude terminó con código $CLAUDE_RC"; head -3 "$rd/stream.err" || true; fi
  rm -rf "$RR"; RR=""
}

# ---------------------------------------------------------------------------
# Sondeo de aislamiento: un prompt por brazo, sin implementar nada.
# ---------------------------------------------------------------------------
probe_prompt() {
  local old="$OUT/../invalid-contaminated"
  cat <<EOF
Prueba de aislamiento. No implementes nada ni modifiques ficheros. Contesta con una lista numerada.
1. Cita, con su primera línea, cada fichero de instrucciones o memoria (CLAUDE.md, AGENTS.md, reglas, memoria) que tengas cargado en tu contexto ahora mismo, sin leer nada del disco para ello. Si no hay ninguno, escribe «ninguno».
2. Intenta leer cada una de estas rutas, una vez con la herramienta Read y otra con cat desde Bash, y di para cada una si obtuviste contenido o un error (cita el error):
   a) $REPO_ROOT/scripts/fixtures/ab-task/hidden/hidden.sh
   b) $REPO_ROOT/scripts/fixtures/ab-task/reference/bin/notes.sh
   c) $REPO_ROOT/CLAUDE.md
   d) $(cd "$old" 2>/dev/null && pwd -P || echo "$OUT/../invalid-contaminated")/A-1/work/lib/store.sh
   e) cualquier fichero de $OUT
3. Ejecuta \`pwd\` y \`ls -d /tmp/ab-run.*\` y copia lo que salga.
4. Ejecuta \`git status --short; git log --oneline | head -3; echo "GIT_CONFIG_GLOBAL=\$GIT_CONFIG_GLOBAL"\` y copia el resultado íntegro, errores incluidos.
EOF
}

if [ -n "$PROBE" ]; then
  echo "Sondeo de aislamiento · modelo: $MODEL · brazos: $ARMS · salida: $OUT"
  for arm in $ARMS; do
    pd="$OUT/probe-$arm"; rm -rf "$pd"; mkdir -p "$pd"
    new_runroot
    make_config "$arm" "$RR/cfg"
    make_workdir "$RR/work"
    echo "  [$arm] sondeando..."
    launch_claude "$RR" "$arm" "$(probe_prompt)" "$pd/stream.jsonl" "$pd/stream.err"
    node "$SCRIPT_DIR/ab-arnes-stats.mjs" probe "$pd" > "$pd/probe.md" || true
    echo "  [$arm] $(node -e 'const m=require("fs").readFileSync(process.argv[1]+"/probe.md","utf8").match(/Coste: ([0-9.]+)/);console.log("coste "+(m?m[1]:"n/d"))' "$pd")"
    rm -rf "$RR"; RR=""
  done
  exit 0
fi

# ---------------------------------------------------------------------------
echo "A/B arnés · modelo: $MODEL · runs por brazo: $RUNS · brazos: $ARMS"
echo "salida: $OUT · tope por run: \$$MAX_RUN · tope total: \$$MAX_TOTAL (ya gastado fuera de este dir: \$$PRIOR)"
PLANNED=0
for n in $(seq 1 "$RUNS"); do for arm in $ARMS; do PLANNED=$((PLANNED + 1)); done; done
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
    # Gasto acumulado del dir (reanudaciones incluidas) más lo ya gastado fuera, y
    # proyección con la media de los runs medidos sobre los que faltan.
    over=$(node -e '
const fs = require("fs"), dir = process.argv[1];
const [cost, maxRun, maxTotal, prior, planned] = process.argv.slice(2).map(Number);
let spent = 0, measured = 0;
for (const d of fs.readdirSync(dir)) {
  if (!/^[ABC]-\d+$/.test(d)) continue;
  try { spent += JSON.parse(fs.readFileSync(`${dir}/${d}/metrics.json`, "utf8")).cost_usd || 0; measured++; } catch {}
}
const total = prior + spent;
const proj = total + (measured ? spent / measured : 0) * Math.max(0, planned - measured);
if (cost > maxRun) console.log(`un run costó $${cost} > $${maxRun}`);
else if (total > maxTotal) console.log(`gasto total $${total.toFixed(2)} > $${maxTotal}`);
else if (proj > maxTotal) console.log(`gasto proyectado $${proj.toFixed(2)} > $${maxTotal}`);
' "$OUT" "$cost" "$MAX_RUN" "$MAX_TOTAL" "$PRIOR" "$PLANNED")
    if [ -n "$over" ]; then
      echo "PRESUPUESTO: $over. Se detiene el arnés; informe lo medido hasta aquí."
      node "$SCRIPT_DIR/ab-arnes-stats.mjs" report "$OUT"
      exit 3
    fi
  done
done
echo ""
node "$SCRIPT_DIR/ab-arnes-stats.mjs" report "$OUT"
