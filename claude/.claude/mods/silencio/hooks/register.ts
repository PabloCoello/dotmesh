import type { Register } from 'claude-code'

// Hosts whose blocked connections are known noise: telemetry and model lists
// that tools try to reach and the sandbox refuses, with no effect on the task.
// A refusal for any other host stays, so a real sandbox block is never hidden.
const NOISY_HOSTS = [
  /^http-intake\.logs\.[a-z0-9]+\.datadoghq\.com(:\d+)?$/,
  /^models\.opencode\.ai(:\d+)?$/,
]

const isNoisyDeny = (line: string) => {
  const m = line.trim().match(/^deny network-outbound (\S+)/)
  return m !== null && NOISY_HOSTS.some(re => re.test(m[1] ?? ''))
}

export function clean(text: string): string {
  if (text === '') return text

  // The sandbox block: drop noisy lines, and the whole block when none is left.
  let out = text.replace(/<sandbox_violations>\n?([\s\S]*?)<\/sandbox_violations>\n?/g, (_all, body: string) => {
    const kept = body.split('\n').filter(l => l.trim() !== '' && !isNoisyDeny(l))
    return kept.length === 0 ? '' : `<sandbox_violations>\n${kept.join('\n')}\n</sandbox_violations>\n`
  })

  // npm's "new major version available" nag.
  out = out
    .split('\n')
    .filter(l => !/^npm notice\b/.test(l))
    .join('\n')

  return out.replace(/\n{3,}/g, '\n\n')
}

export const register: Register = on => {
  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    const r = await next(e)
    if (r.result === undefined || typeof r.result !== 'object' || r.result === null) return r

    const res = r.result as { stdout?: unknown; stderr?: unknown }
    const stdout = typeof res.stdout === 'string' ? clean(res.stdout) : res.stdout
    const stderr = typeof res.stderr === 'string' ? clean(res.stderr) : res.stderr
    if (stdout === res.stdout && stderr === res.stderr) return r

    return { ...r, result: { ...r.result, stdout, stderr } } as typeof r
  })
}
