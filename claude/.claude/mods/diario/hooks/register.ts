import type { EngineInterface as Api, Register } from 'claude-code'

// A pause between events longer than this is idle time and does not count.
export const IDLE_MS = 10 * 60 * 1000

export type Tramo = { repo: string; rama: string; minutos: number }

export type Sesion = {
  version: 1
  sesion: string
  maquina: string
  sistema: string
  inicio: string
  fin: string
  minutos_activos: number
  turnos: number
  tramos: Tramo[]
}

// Pure bookkeeping, kept apart from $ so the tests can drive it.
export class Contador {
  private last: number | null = null
  private busy = false
  private where: { repo: string; rama: string } | null = null
  readonly tramos = new Map<string, Tramo>()
  turnos = 0

  constructor(readonly inicio: number) {}

  at(repo: string, rama: string) {
    this.where = { repo, rama }
  }

  // Credits the time since the last event to the current repo and branch.
  tick(now: number) {
    if (this.last !== null && this.where !== null) {
      const delta = now - this.last
      if (this.busy || delta <= IDLE_MS) {
        const key = `${this.where.repo}\u0000${this.where.rama}`
        const t = this.tramos.get(key) ?? { ...this.where, minutos: 0 }
        t.minutos += delta / 60000
        this.tramos.set(key, t)
      }
    }
    this.last = now
  }

  start(now: number) {
    this.tick(now)
    this.busy = true
  }

  end(now: number) {
    this.tick(now)
    this.busy = false
    this.turnos += 1
  }

  snapshot(base: Omit<Sesion, 'minutos_activos' | 'turnos' | 'tramos' | 'inicio' | 'fin' | 'version'>, now: number): Sesion {
    const tramos = [...this.tramos.values()]
      .map(t => ({ ...t, minutos: Math.round(t.minutos * 10) / 10 }))
      .filter(t => t.minutos > 0)
    return {
      version: 1,
      ...base,
      inicio: new Date(this.inicio).toISOString(),
      fin: new Date(now).toISOString(),
      minutos_activos: Math.round(tramos.reduce((n, t) => n + t.minutos, 0) * 10) / 10,
      turnos: this.turnos,
      tramos,
    }
  }
}

export function rutaRegistro(dir: string, inicio: number, maquina: string, sesion: string): string {
  const d = new Date(inicio)
  const y = String(d.getFullYear())
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = `${y}-${m}-${String(d.getDate()).padStart(2, '0')}`
  return `${dir}/registro/${y}/${m}/${day}_${maquina}_${sesion.slice(0, 8)}.json`
}

async function run($: Api, argv: string[], cwd?: string): Promise<string | null> {
  try {
    const r = await $.process.run(argv, { ...(cwd ? { cwd } : {}), timeoutMs: 5000 })
    return r.exitCode === 0 ? r.stdout.trim() : null
  } catch {
    return null
  }
}

async function dondeEstoy($: Api): Promise<{ repo: string; rama: string }> {
  const cwd = await $.session.cwd()
  const out = await run($, ['git', 'rev-parse', '--path-format=absolute', '--git-common-dir', '--abbrev-ref', 'HEAD'], cwd)
  if (out === null) return { repo: cwd.split('/').pop() || cwd, rama: '' }
  const [common = '', rama = ''] = out.split('\n')
  // The common dir names the main checkout even from a worktree: <repo>/.git
  const repo = common.replace(/\/\.git$/, '').split('/').pop() || cwd
  return { repo, rama }
}

// The session's bookkeeping. A reload starts it over, which loses at most the
// time since the last save.
let contador: Contador | null = null
let ruta: string | null = null
let base: { sesion: string; maquina: string; sistema: string } | null = null

async function guardar($: Api) {
  if (contador === null || ruta === null || base === null) return
  const snap = contador.snapshot(base, Date.now())
  if (snap.tramos.length === 0) return
  try {
    await $.fs.write(ruta, JSON.stringify(snap, null, 2) + '\n')
  } catch (err) {
    $.ui.log(`diario: no se pudo escribir ${ruta}: ${String(err)}`)
  }
}

async function situar($: Api) {
  if (contador === null) return
  const { repo, rama } = await dondeEstoy($)
  contador.at(repo, rama)
}

async function iniciar($: Api) {
  if (contador !== null) return
  const home = (await $.env.get('HOME')) ?? ''
  const dir = (await $.env.get('BITACORA_DIR')) ?? `${home}/Documents/GitHub/bitacora`
  const existe = await $.fs.stat(`${dir}/registro`).then(() => true, () => false)
  if (!existe) return

  const info = await $.session.info()
  const sesion = (info.transcriptPath ?? '').split('/').pop()?.replace(/\.jsonl$/, '') || crypto.randomUUID()
  const maquina = (await run($, ['hostname', '-s'])) ?? 'desconocida'
  const sistema = (await $.session.machine()).sysname
  const now = Date.now()

  contador = new Contador(now)
  base = { sesion, maquina, sistema }
  ruta = rutaRegistro(dir, now, maquina, sesion)
  await situar($)
  contador.tick(now)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const result = await next(e)
    await iniciar($)
    return result
  })

  on('prompt.submit', async ($, e, next) => {
    await iniciar($)
    contador?.start(Date.now())
    return next(e)
  })

  on('tool.call', async ($, e, next) => {
    const result = await next(e)
    if (contador !== null) {
      contador.tick(Date.now())
      if (e.tool === 'Bash' || e.tool === 'EnterWorktree' || e.tool === 'ExitWorktree') await situar($)
    }
    return result
  })

  on('turn.complete', async ($, e, next) => {
    const result = await next(e)
    await iniciar($)
    contador?.end(Date.now())
    await situar($)
    await guardar($)
    return result
  })

  on('session.end', async ($, e, next) => {
    contador?.tick(Date.now())
    await guardar($)
    return next(e)
  })
}
