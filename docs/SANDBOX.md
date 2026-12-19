# Sandbox de Bash: postura, mediciones y casos

Referencia larga del sandbox de Bash de Claude Code en esta máquina. Las reglas
que cambian el comportamiento del agente están, resumidas, en
`claude/.claude/AGENTS.md`; aquí queda el razonamiento y la historia de
mediciones que las sostiene. La plantilla `claude/.claude/settings.json` es la
fuente de la postura; la prueba `make test-flow-hooks` la fija.

## Parte 1. Reglas y mediciones (texto de las instrucciones globales)

Texto que antes vivía en las instrucciones globales. Se conserva tal cual, con
las fechas de cada medición.


Activo en toda la máquina desde el 13-09-2026 (`sandbox.enabled` en
`~/.claude/settings.json`). Con `defaultMode: bypassPermissions` es el único
freno real que queda, así que no lo esquives por comodidad.

- **Dentro de la caja solo se escribe** en el directorio de trabajo, el temporal
  de sesión y `~/.npm`. El resto de `$HOME` no, aunque el comando parezca
  inofensivo. Para temporales usa `$TMPDIR`, nunca `/tmp` a pelo.
- **Sin `bubblewrap` y `socat` la sesión no arranca**, porque la plantilla lleva
  `failIfUnavailable`. Correr sin caja y no enterarse es peor que no correr.
- **Tres comandos corren fuera** (`excludedCommands`): `stow` y `make`, que
  escriben por todo `$HOME` cuando instalan dotfiles; y `gh`, que dentro de la
  caja pierde el token del llavero y se degrada a anónimo sin decirlo.
- **La exclusión vale para el comando que lanzas, no para lo que ese comando
  lance.** Dentro de un script todo hereda la caja. Por eso un harness que
  arranca sesiones headless se corre por su target de `make`, no llamando al
  script: un `claude -p` anidado dentro de la caja falla con «Not logged in».
- **La exclusión solo alcanza al comando desnudo, y eso es nuevo.** Hasta la
  2.1.274 bastaba con que un comando de la cadena estuviera excluido para que
  saliera fuera la llamada entera: medido el 14-09 y el 20-09, en
  `gh --version; echo "$TMPDIR"` el `echo` también corría fuera, con `TMPDIR`
  vacío y 826 procesos del anfitrión frente a 6 desde dentro. Vuelto a medir el
  02-10-2026 contra la 2.1.287, esa misma línea da `TMPDIR` puesto y 5
  procesos: la cadena ahora corre **dentro**. El agujero se cerró entre las dos
  versiones. Upstream no documenta ni el agujero ni su cierre, así que la lista
  se queda en tres por prudencia y porque nada nuevo pide entrada, ya no
  porque una entrada arrastre la cadena.
- **Una redirección o una tubería bastan para meter la llamada en la caja.**
  Medido el 02-10-2026 con un Makefile sonda que imprime `TMPDIR` y cuenta
  `/proc`: el target desnudo ve 801 procesos y `TMPDIR` vacío; con
  `> fichero 2>&1` ve 7 y `TMPDIR` puesto; con `| cat`, 8. Las comillas de una
  asignación no influyen. Por eso un target del banco redirigido a un log muere
  con «Read-only file system» contra un segundo repositorio, mientras que el
  mismo target sin redirección construye su brazo. Lanza `make` desnudo y deja
  que el arnés capture la salida.
- **La escotilla también se queda sin `TMPDIR`.** Un comando lanzado con
  `dangerouslyDisableSandbox` no lo tiene,
  así que `"$TMPDIR/cuerpo.md"` queda en `/cuerpo.md` y muere contra la
  raíz de solo lectura; ahí va una ruta absoluta al scratchpad de la sesión. Y la
  exclusión no entra en un bucle ni en un `$( )`: un `gh` llamado así corre
  dentro y vuelve anónimo, que parece un 401 y no un problema de la caja.
- **La escotilla se queda abierta a propósito**, con una semana de uso medida
  detrás (el recuento y las causas están en la segunda parte de este fichero). Cerrarla
  obligaría a excluir más comandos, y una exclusión es peor aunque ya no
  arrastre la cadena: vale para siempre y para todo uso de ese comando, sin
  dejar rastro, mientras que la escotilla va comando a comando y queda en la
  transcripción.
- **`allowWrite` concede una caché de datos, nunca un directorio cuyo contenido
  se ejecuta desde fuera.** Por eso `~/.cache/pre-commit`, `~/.cache/uv` y
  `~/.local/share/uv` se evaluaron y se descartaron: guardan entornos de hooks,
  entornos de proyecto e intérpretes que luego corren sin confinar. Lo que
  necesiten esos comandos sale por la escotilla. Y en Linux la caja monta rutas
  concretas y descarta en silencio cualquier entrada con comodín.
- **La bitácora entra solo por sus carpetas de datos.** `proyectos/` (planes,
  handoffs y checkpoints de cada repo) y `diario/` son texto que nadie ejecuta.
  Su `scripts/` y su `.git/` quedan fuera: un comando confinado podría dejar ahí
  código que luego corre sin caja. `registro/` tampoco hace falta, porque lo
  escribe el mod `diario`, que ya corre fuera del sandbox.
- **Desde dentro de la caja solo se sale a ocho dominios**
  (`sandbox.network.allowedDomains`): `api.anthropic.com`,
  `registry.npmjs.org`, `github.com`, `api.github.com`, `codeload.github.com`,
  `objects.githubusercontent.com`, `gitlab.semantiqa.dev`, el GitLab propio,
  dado de alta a petición de la persona el 29-09-2026, y
  `plane.derivasoftware.dev`, el Plane propio, dado de alta igual el
  02-10-2026. Con `strictAllowlist` en `true`. Las entradas van sin puerto: las
  siete anteriores tampoco lo llevan, la salida va por un proxy HTTP/HTTPS y
  443 es el único puerto al que llega. Medido el 28-09-2026 en sesiones headless aisladas: con la lista
  puesta, `github.com` devuelve 200 y `example.org` cae con `curl: (56) CONNECT
  tunnel failed, response 403`; sin ella, los dos devuelven 200. El `curl` no
  dice qué host cayó, pero el aviso que te llega sí (`deny network-outbound
  example.org:443`). Corta `curl`, `npm`, `git`, `uv` y `pip` directos. No
  alcanza a los tres excluidos, que corren fuera y por tanto fuera de la
  lista: `api.github.com` no es lo que hace funcionar a `gh`. Tampoco a
  WebFetch, que no va en la caja. Un servidor en localhost sigue funcionando. Un
  dominio no cubre sus subdominios, por eso los de GitHub van uno a uno. Si algo
  hace falta de verdad, se apunta con el comando que provocó la denegación y se
  da de alta en la plantilla; el GitLab y el Plane propios son las dos entradas
  que no salieron de una denegación, y van registradas así. Por la escotilla no: quita también el
  confinamiento del sistema de ficheros, así que sale más caro de lo que
  arregla. Y ojo con lo que la lista sigue permitiendo: npm, los archivos de
  GitHub y el GitLab dejan traerse código que luego corre sin confinar, y
  GitHub, el GitLab y el Plane son además destinos de escritura si el comando
  alcanza un token del entorno.
- **Un fallo de red sin aviso de sandbox no es la lista.** `git` por SSH muere
  dentro de la caja con `ssh: Could not resolve hostname github.com: Temporary
  failure in name resolution`, igual con lista que sin ella (medido el
  28-09-2026). La salida va por un proxy HTTP/HTTPS, así que el puerto 22 no
  tiene ni DNS ni ruta, y que `github.com` esté listado da lo mismo. Por eso la
  red por SSH sale por la escotilla, y no es cosa de la lista. La señal es el
  formato: una denegación de la lista siempre trae un bloque
  `<sandbox_violations>` con `host:puerto`. Si no lo hay, es otro problema y no
  se arregla dando de alta un dominio.
- **La plantilla llega por `make sync-claude-settings`, no por `make stow`.** Este
  fichero puede describir una postura que la máquina todavía no tiene. Si la
  lista de arriba importa para lo que vas a hacer, compruébalo con
  `jq '.sandbox.network' ~/.claude/settings.json`.
- **Un `.mcp.json` o un `settings.json` vacío lo ha dejado el sandbox.** Mientras
  corre cada comando, la caja pone un fichero de 0 bytes y solo lectura en cada
  ruta protegida que no existe (`.mcp.json` aquí y en las carpetas superiores,
  `.claude/settings*.json`, `.bashrc`, `.gitconfig`) y lo quita al acabar. Si la
  sesión muere de golpe, se queda: «MCP config is not a valid JSON» o permisos
  que no se guardan. `claude doctor` los lista; bórralos con `rm` fuera de la
  caja y sin otra sesión abierta en esa carpeta. `/sandbox` no los arregla,
  porque la lista es fija. Desde dentro de la caja esas rutas se ven como
  `/dev/null` aunque no haya nada en disco: compruébalo fuera.
- **Tres casos salen a la primera.** Son los que siempre acaban fuera y no
  ejecutan código de terceros, así que se lanzan con `dangerouslyDisableSandbox`
  desde el primer intento, sin probar antes dentro:
  - `git fetch`, `pull`, `push` y `clone` contra un remoto SSH (`git@…`):
    dentro no hay ni DNS ni ruta al puerto 22;
  - una llamada que solo contiene `gh`, sin tubería ni redirección: ya está en
    `excludedCommands`, así que lanzarla fuera no abre nada nuevo, y evita que
    un `--body` de varias líneas la meta en la caja, donde falla con un error de
    certificado (medido el 09-10-2026). Si necesitas procesar la salida, hazlo
    en una llamada aparte;
  - un `git checkout`, `switch`, `rebase`, `merge` o `pull` en el checkout de
    dotmesh cuando el cambio toca `claude/.claude/`: la caja ve esas rutas a
    través de `~/.claude/`, protegido contra escritura, y git se queda a medias
    con el árbol en un estado intermedio (medido el 09-10-2026). Vale mientras
    dotmesh no tenga hooks de git: si se añaden, este caso los ejecutaría sin
    confinar y deja de estar en la lista.

  Probarlos dentro no protege nada y cuesta una llamada, tokens y, en el
  tercero, un árbol roto. Esta lista es lo que ha salido de apuntar los casos
  recurrentes; un caso nuevo entra aquí solo con su medición, no por comodidad.
- **Todo lo demás, `dangerouslyDisableSandbox` solo tras un fallo con
  evidencia** (`Operation not permitted`, socket denegado, ruta fuera de lo
  permitido), y comando a comando. No lo actives preventivamente ni lo
  arrastres al siguiente. Eso incluye `pre-commit`, `uv`, los sockets y
  cualquier escritura en `~/.claude/` fuera del caso de arriba: lo que la caja
  protege es el código que no escribes tú (`npm install`, tests, hooks, scripts
  descargados) y los ajustes que la sostienen, y su primer intento va dentro.


## Parte 2. Notas de implementación en el repositorio

Texto que antes vivía en la guía del repositorio (`AGENTS.md`). Está en inglés,
como el resto de esa guía. Explica el porqué de cada decisión de la plantilla y
el hook `explain-sandbox-failure`. Donde habla de «el flujo» o de los
subagentes `build` y `review` se refiere al flujo retirado en el ADR 0005.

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
