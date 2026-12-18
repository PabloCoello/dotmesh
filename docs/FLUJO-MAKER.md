# Flujo maker (retirado)

El flujo obligatorio por fases (persona `maker`, subagentes `build` y `plan`,
hooks de revisión y de commit por slice) se retiró el 19-12-2026. Un A/B/C
medido mostró las mismas pruebas ocultas con la mitad del coste sin él. La
decisión, las cifras y los límites están en
[`adr/0005-arnes-adelgazado.md`](adr/0005-arnes-adelgazado.md).

Lo que queda: las skills de proceso (`spec-driven-development`,
`planning-and-task-breakdown`, `incremental-implementation`,
`test-driven-development`, `code-review-and-quality`…) siguen en
`agents/.agents/skills/`, pero las invoca la persona con `/nombre`, y los
subagentes `review`, `security`, `editor`, `maths` y `reviser` se llaman cuando
hacen falta. Ningún hook bloquea el cierre de un turno.
