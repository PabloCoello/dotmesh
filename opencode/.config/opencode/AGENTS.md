# Convenciones globales de agente

Instrucciones de comportamiento para OpenCode en esta máquina.
Alineadas con la política de [dotmesh](~/Documentos/GitHub/dotmesh) (`AGENTS.md`),
que es la fuente de verdad de las convenciones compartidas entre Claude Code,
OpenCode y Codex. Los proyectos pueden tener su propio `AGENTS.md` que prevalece
sobre este archivo.

> OpenCode no expande `@import`, así que este fichero contiene el texto íntegro
> en lugar de un stub con referencia.

## Git

- **Sin autoría de LLM en metadatos de Git.** Mensajes de commit, nombres de rama
  y trailers describen la intención humana y el cambio en el repositorio, no la
  herramienta de IA que ayudó. No añadas `Co-authored-by`, `Author`,
  `Signed-off-by`, `Generated-by`, slugs de rama ni atribución similar para
  OpenCode, Claude, Codex, Copilot, ChatGPT u otro LLM/agente, salvo que el
  usuario lo pida explícitamente con esa atribución exacta.
- **Push y PR solo a petición.** Los commits locales en una rama de trabajo son
  parte normal del flujo y no requieren que el usuario los pida. No hagas push ni
  abras PR sin que el usuario lo pida. No commitees directamente en la rama por
  defecto: si estás en ella, crea una rama antes.
- **Flujo Git autónomo (`/super-git`).** Gestiona el ciclo no destructivo de
  principio a fin: fetch, fast-forward cuando sea seguro, nombre de rama, commits
  semánticos incrementales, verificación, push y creación de PR. Prefiere trabajo
  branch-first y por slices antes que ordenar a posteriori un worktree sucio. Si el
  diff pendiente ya está enredado, sepáralo solo donde los límites estén claros y
  pregunta antes de stagear hunks ambiguos.
- **No operaciones destructivas sin permiso.** Nada de force-push, `reset --hard`,
  `clean` destructivo, descartar trabajo, stagear secretos, pushear a la rama por
  defecto ni cambiar la identidad de Git sin confirmación explícita.

## Artefactos de trabajo

- No crees `SPEC.md`, `PLAN.md`, `TODO.md`, `NOTES.md`, `CHECKPOINT.md` en la raíz
  salvo petición explícita.
- Por defecto, trabaja en conversación. Solo persiste artefactos si el usuario lo
  pide, si la tarea es larga o si hay riesgo real de perder contexto.
- Planificación persistente en `.ai/tasks/YYYY-MM-DD-slug/{spec.md,plan.md}`.
- Scratch temporal en `.ai/tmp/`.
- Por defecto solo se ignora `.ai/tmp/`. Cada proyecto decide si versiona
  `.ai/tasks/`.

## Secretos

- **Nunca metas secretos en el repositorio.** Tokens y credenciales se cargan
  fuera de banda. Los servidores MCP reciben secretos por variables de entorno, no
  por configuración commiteada.

## Recuperación de errores de herramientas

- Carga `tool-error-recovery` antes de reintentar una herramienta fallida. Como
  máximo hay un reintento y solo para lecturas claramente idempotentes.
- No reintentes escrituras, Git/Stow destructivo, red autenticada ni MCP mutables.
  Conserva el exit/status y un resumen de stderr sin datos sensibles; si el fallo se repite,
  para.
- Usa permisos nativos, sandbox y aprobaciones antes que plugins o hooks. No
  dependas de `wait-for-user` ni de `reflect`.

## Scripts de shell

- Defensivos e idempotentes: `set -e`, `mkdir -p`, comprobaciones `[ -e ]`, sin
  valores por defecto destructivos.

## Comunicación

- **Concisión al reportar.** Cuando reportes información directamente, sé
  extremadamente conciso: sacrifica la gramática si hace falta para ganar
  concisión.

## Esperar intervención humana

- Si el siguiente paso seguro depende de una persona, para y pregunta (la skill
  `wait-for-user` lo detalla si está disponible).
- En OpenCode, solo los agentes `primary` usan la herramienta nativa `question`:
  pregunta cerrada, opción recomendada primero, sin pedir secretos. Tras llamar a
  `question`, no uses más herramientas hasta recibir respuesta.
- En subagentes, Claude, Codex o flujos de solo texto, emite una sola línea
  `WAIT_FOR_USER: <decisión concreta>` y detente. No hagas polling, sleep,
  daemon, job board ni plugins para esperar.

## Idioma

- Prosa de cara al usuario en **español peninsular** (READMEs, documentos, fichas).
  Mantén el idioma existente al editar.
- Las skills `castellano-peninsular` y `anti-ai-style` se cargan al redactar
  documentos, informes, texto visible de una interfaz o diapositivas, no al
  responder en el chat.
- Un documento de más de unos pocos apartados (manual, informe, propuesta, README
  largo) se planifica antes con `plan-documento` y se redacta con
  `redaccion-explicativa`. Si es largo o va a un cliente, el plan se aprueba
  antes de redactar.

## Skills compartidas

- Las skills viven en `~/.agents/skills/` (fuente canónica en
  `dotmesh/agents/.agents/skills/`). No las dupliques dentro de un proyecto.

## Terminal Browser

- Lleva un parche que apaga el aislamiento de sitios de Chromium, y su perfil tiene
  abierta la sesión de claude.ai. Ábrelo solo con páginas propias: artefactos de
  claude.ai del usuario, ficheros HTML locales o un servidor en `localhost`. Nada de
  webs externas ni de artefactos que haya compartido otra persona; para eso está el
  navegador normal.
- Nunca ejecutes `terminal-browser upgrade`: se salta el pin y quita el parche. Se
  actualiza con `make terminal-browser-install` en dotmesh.
