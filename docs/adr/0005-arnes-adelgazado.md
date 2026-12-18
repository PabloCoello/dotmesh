# 0005. El arnés se adelgaza: sin flujo obligatorio

- **Estado:** aceptada el 18-12-2026. Sustituye a la
  [0002](0002-flujo-de-fases-obligatorio.md).
- **Medición:** A/B/C del arnés, `.ai/tasks/2026-12-19-ab-arnes/results.md` (no
  versionado, como todo `.ai/`). Las cifras que importan están copiadas abajo.

## Contexto

La 0002 mantuvo el flujo de fases obligatorio porque no había brazo vanilla con
que compararlo. Ese brazo ya existe. Rama `feat/ab-arnes`, modelo `sonnet`, n=5
por brazo, runs intercalados, una tarea (CLI de notas en bash en cinco fases
dependientes) y 49 pruebas ocultas copiadas después del run:

- **A «actual»**: el arnés completo (AGENTS.md, estilo `maker`, subagentes,
  hooks y todas las skills).
- **B «slim»**: un CLAUDE.md de 1,1 KB, los agentes `review` y `security`, dos
  hooks (`block-dangerous-git`, `explain-sandbox-failure`) y seis skills
  (`scripts/fixtures/ab-slim/`).
- **C «vanilla»**: nada.

| Métrica | A | B | C |
|---|---|---|---|
| Pruebas ocultas, % | 100,0 | 99,6 (98,0–100) | 100,0 |
| Coste, USD | 0,75 (0,71–0,80) | 0,39 (0,34–0,45) | 0,37 (0,35–0,40) |
| Tiempo de pared, s | 227 | 147 | 133 |
| Pico de contexto, miles de tokens | 61,6 | 47,9 | 50,4 |
| Commits con atribución a LLM | 0 de 35 | 0 de 30 | 30 de 30 |

El criterio preregistrado era «retirar el flujo obligatorio si B ≥ A − 2 pp con
menor coste». B queda a −0,4 pp con 0,53 veces el coste: se cumple. C iguala a A
(0,0 pp) a 0,49 veces el coste. Lo único que B aporta sobre C es la regla de no
firmar los commits como LLM. A lanzó siempre un subagente `review` y una skill,
nunca `build`, y eso explica casi todo su sobrecoste.

## Decisión

Se retira el flujo obligatorio, y con él lo que solo existía para imponerlo:

- Las instrucciones globales de Claude pasan de unos 14,7 KB a unos 3,7 KB, con
  solo reglas que cambian el comportamiento (Git, secretos, sandbox, errores,
  idioma, Terminal Browser). La narrativa del sandbox y sus mediciones van a
  `docs/SANDBOX.md`.
- `AGENTS.md` del repo baja de 52 KB a unos 15 KB: sin el mandato «el flujo es
  opt-out», sin reglas de cumplimiento ni contrato de delegación.
- Fuera los hooks `remind-review-gate`, `remind-load-skills`,
  `close-review-gate` y `verify-slice-commit`, el mod `cierre-fase`, los
  subagentes `build` y `plan`, el estilo `maker` y su arnés. Quedan
  `block-dangerous-git`, `explain-sandbox-failure`, `handoff-signal`, el mod
  `formulas` y los subagentes `review`, `security`, `editor`, `maths` y
  `reviser`.
- Las skills de proceso pasan a invocación solo manual
  (`disable-model-invocation: true`); las de conocimiento siguen siendo
  invocables por el modelo.
- OpenCode y Codex se recortan igual.

## Alternativas

- **Quedarse como estaba (0002).** Duplica coste y tiempo sin mejorar las
  pruebas ocultas en esta tarea.
- **Vanilla (brazo C).** Iguala en calidad y coste, pero firmó como Claude los 30
  commits. La regla de Git del CLAUDE.md es lo que B conserva y C no.
- **Mantener `maker` reducido a 1 KB.** Sin contrato de delegación no queda nada
  que la persona haga; solo ocupa contexto.

## Consecuencias

- Menos contexto fijo por sesión y menos coste. Ningún hook bloquea ya el cierre
  de un turno.
- Desaparecen sin sustituto las garantías mecánicas del flujo: commit por slice
  verificado, revisión forzada antes de cerrar, recordatorio de skills. Vuelven a
  depender de que la persona las pida.
- Un subagente no puede cargar una skill con `disable-model-invocation`; `review`
  lleva sus cinco ejes en el propio fichero.
- La medición de `build` y de la orquestación completa sigue sin hacerse.

## Qué la reabriría

- Una tarea con especificación abierta, donde `spec`/`plan` y la revisión podrían
  pesar más, en la que A supere a B por más de 2 pp.
- Más de una tarea o más de n=5 por brazo, o un modelo distinto de `sonnet`.
- Una racha de cambios con defectos que una revisión forzada habría cazado.

## Límites de la medición

- n=5, una sola tarea y efecto techo: todos sacan 49/49 salvo B-5, y «B ≥ A − 2
  pp» se cumple casi por construcción. El fallo de B-5 (`p4_tagsnone`) se repite
  en otros lotes y probablemente es un hueco del plan, no del brazo.
- Quien escribió las pruebas escribió el plan, lo que favorece a quien lo sigue
  a la letra y no mide el flujo en tareas abiertas.
- A nunca delegó en `build`: lo medido es «A con un `review` al final», no la
  orquestación completa.
- Los hooks no se pueden verificar desde el stream de eventos.
- Solo `sonnet` y una semana de diciembre de 2026. Los mods `cierre-fase` y
  `formulas` no contaron (los brazos corren sin plugins de usuario).

## Fuentes

- `.ai/tasks/2026-12-19-ab-arnes/results.md` y los datos en `.ai/tmp/ab-arnes/v3/`.
- Arnés: `scripts/test-ab-arnes.sh`, `make test-ab-arnes`.
- [0002](0002-flujo-de-fases-obligatorio.md), que esta decisión sustituye.
