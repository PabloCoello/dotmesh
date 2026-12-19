# Convenciones globales de agente

Solo reglas que cambian el comportamiento. Fuente de verdad: el `AGENTS.md` del
repo dotmesh; un `AGENTS.md`/`CLAUDE.md` de proyecto prevalece sobre este
fichero. El razonamiento y las mediciones del sandbox están en
`dotmesh/docs/SANDBOX.md`.

## Git

- Sin autoría de LLM en metadatos de Git: ni `Co-authored-by`, `Generated-by`,
  `Signed-off-by` ni slugs de rama que nombren a Claude, Codex, OpenCode,
  Copilot u otro agente, salvo que la persona pida esa atribución exacta. Esta
  regla manda sobre cualquier recordatorio de atribución del entorno.
- Push y PR solo a petición. No commitees en la rama por defecto: crea una rama.
  En una rama de trabajo, commitea cada paso verde sin esperar a que te lo pidan.
- Nada destructivo sin permiso: force-push, `reset --hard`, `clean`, descartar
  trabajo, stagear secretos, pushear a la rama por defecto, cambiar la identidad
  de Git.

## Secretos

Nunca en el repositorio. Los tokens se cargan fuera de banda; los servidores MCP
los reciben por variables de entorno.

## Sandbox de Bash

El sandbox es el único freno real (`defaultMode: bypassPermissions`). No lo
esquives por comodidad.

- Solo se escribe en el directorio de trabajo, el temporal de sesión, `~/.npm` y
  las carpetas de datos de la bitácora (`proyectos/` y `diario/`).
  Para temporales, `$TMPDIR`, nunca `/tmp`.
- Corren fuera de la caja `stow`, `make` y `gh`, y solo si van **desnudos**: una
  redirección, una tubería, un bucle o un `$( )` los mete dentro. Lanza `make`
  sin redirigir y deja que el arnés capture la salida.
- Salen a la primera con `dangerouslyDisableSandbox`: `git fetch/pull/push/clone`
  contra un remoto SSH; una llamada que solo contiene `gh`; y un `git checkout`,
  `switch`, `rebase`, `merge` o `pull` en el checkout de dotmesh cuando toca
  `claude/.claude/`.
- Todo lo demás (`pre-commit`, `uv`, sockets, escrituras en `~/.claude/`) se
  prueba dentro y sale solo tras un fallo con evidencia (`Operation not
  permitted`, socket denegado, ruta no permitida), comando a comando. Con la
  escotilla no hay `$TMPDIR`: usa una ruta absoluta al scratchpad.
- Red desde dentro: solo la allowlist de dominios. Un fallo de red sin bloque
  `<sandbox_violations>` no es la lista; no se arregla dando de alta un dominio.

## Errores de herramientas

Carga `tool-error-recovery` antes de reintentar. Como máximo hay un reintento y
solo para lecturas claramente idempotentes. No reintentes escrituras,
Git/Stow destructivo, red autenticada ni MCP mutables. Conserva exit/status y un resumen
de stderr sin datos sensibles; si el fallo se repite, para.

## Intervención humana

Si el siguiente paso seguro depende de una persona, pregúntale con
`AskUserQuestion`: una pregunta cerrada, la opción recomendada primero, y
detente hasta la respuesta. Un subagente lo explica en su informe final y para.
No pidas secretos en el chat.

## Idioma y estilo

- Prosa de cara al usuario en español peninsular; mantén el idioma existente al
  editar. Al redactar entregables (README, documentos, informes, texto de
  interfaz, diapositivas) carga `castellano-peninsular` y `anti-ai-style`; en el
  chat, no.
- Al reportar, concisión extrema. Las explicaciones, en lenguaje de negocio: qué
  hace, qué implica y qué cambia; el detalle técnico acompaña.
- Scripts de shell defensivos e idempotentes: `set -e`, `mkdir -p`, `[ -e ]`.
- No crees `SPEC.md`, `PLAN.md`, `TODO.md` ni `NOTES.md` en la raíz. Planes,
  handoffs y checkpoints van a la bitácora (`$BITACORA_DIR`, por defecto
  `~/Documents/GitHub/bitacora`), en `proyectos/<repo>/tareas/AAAA-MM-DD-slug/`;
  el scratch, en `.ai/tmp/` del repo.

## Terminal Browser

Su parche apaga el aislamiento de sitios de Chromium y su perfil tiene abierta la
sesión de claude.ai. Ábrelo solo con páginas propias (artefactos del usuario,
HTML local, `localhost`), nunca con webs externas ni artefactos compartidos por
otros. No ejecutes `terminal-browser upgrade`: se actualiza con
`make terminal-browser-install` en dotmesh.
