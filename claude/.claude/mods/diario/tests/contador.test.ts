import { expect, test } from 'claude-code/testing'

import { Contador, IDLE_MS, rutaRegistro } from '../hooks/register.ts'

const MIN = 60000
const base = { sesion: 'abc', maquina: 'mac', sistema: 'Darwin' }

test('suma turnos y pausas cortas, no las largas', async () => {
  const c = new Contador(0)
  c.at('dotmesh', 'main')
  c.tick(0)
  c.start(2 * MIN) // pausa corta: cuenta 2
  c.end(7 * MIN) // turno: cuenta 5
  c.start(7 * MIN + IDLE_MS + MIN) // pausa larga: no cuenta
  c.end(7 * MIN + IDLE_MS + 4 * MIN) // turno: cuenta 3
  const s = c.snapshot(base, 7 * MIN + IDLE_MS + 4 * MIN)
  expect(s.minutos_activos).toBe(10)
  expect(s.turnos).toBe(2)
})

test('un turno largo cuenta entero aunque supere la pausa', async () => {
  const c = new Contador(0)
  c.at('faro', 'feat/x')
  c.tick(0)
  c.start(0)
  c.end(30 * MIN)
  expect(c.snapshot(base, 30 * MIN).minutos_activos).toBe(30)
})

test('reparte por repo y rama', async () => {
  const c = new Contador(0)
  c.at('dotmesh', 'main')
  c.tick(0)
  c.start(0)
  c.end(4 * MIN)
  c.at('keymesh', 'layout')
  c.start(5 * MIN)
  c.end(8 * MIN)
  const s = c.snapshot(base, 8 * MIN)
  expect(s.tramos).toEqual([
    { repo: 'dotmesh', rama: 'main', minutos: 4 },
    { repo: 'keymesh', rama: 'layout', minutos: 4 },
  ])
})

test('ruta del registro', async () => {
  const t = new Date(2026, 11, 19, 10, 0).getTime()
  expect(rutaRegistro('/b', t, 'mac', '5066fd04-f88d')).toBe('/b/registro/2026/12/2026-12-19_mac_5066fd04.json')
})
