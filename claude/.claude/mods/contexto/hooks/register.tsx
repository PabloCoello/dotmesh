import { atom, read, update } from 'claude-code'
import type { EngineInterface as Api, Register } from 'claude-code'

import type { RepoContext } from '../types'

// Paleta dotmesh (docs/DESIGN.md).
const COLOR = {
  muted: '#9e9e9e',
  branch: '#8FB4E3',
  ticket: '#E3C58A',
  dirty: '#FFAA7A',
  worktree: '#6CB6B0',
  danger: '#E59A9A',
}

// Prefijos de rama que parecen una clave de Jira y no lo son (task-1, feat-2…).
const NOT_TICKETS = new Set(['TASK', 'FEAT', 'FIX', 'CHORE', 'REQUEST', 'WIP', 'PR', 'ISSUE', 'RELEASE', 'HOTFIX', 'V'])

const ctxAtom = atom({ plugin: 'contexto', key: 'ctx' } as const, null)

export function ticketFrom(branch: string): string | null {
  for (const m of branch.matchAll(/(?:^|[^A-Za-z0-9])([A-Za-z][A-Za-z0-9]+)-(\d+)(?![A-Za-z0-9])/g)) {
    const key = (m[1] ?? '').toUpperCase()
    if (!NOT_TICKETS.has(key)) return `${key}-${m[2]}`
  }
  return null
}

async function git($: Api, cwd: string, args: string[]): Promise<string | null> {
  try {
    const r = await $.process.run(['git', ...args], { cwd, timeoutMs: 5000 })
    return r.exitCode === 0 ? r.stdout.trim() : null
  } catch {
    return null
  }
}

async function readContext($: Api): Promise<RepoContext | null> {
  const cwd = await $.session.cwd()
  const head = await git($, cwd, ['rev-parse', '--path-format=absolute', '--show-toplevel', '--git-dir', '--git-common-dir', '--abbrev-ref', 'HEAD'])
  if (head === null) return null

  const [top = '', gitDir = '', commonDir = '', branch = ''] = head.split('\n')
  const status = (await git($, cwd, ['status', '--porcelain'])) ?? ''
  const originHead = await git($, cwd, ['symbolic-ref', '--short', 'refs/remotes/origin/HEAD'])
  const defaultBranch = originHead?.replace(/^origin\//, '') ?? null

  return {
    repo: top.split('/').pop() ?? top,
    branch,
    ticket: ticketFrom(branch),
    dirty: status === '' ? 0 : status.split('\n').length,
    isWorktree: gitDir !== commonDir,
    isDefaultBranch: defaultBranch !== null ? branch === defaultBranch : branch === 'main' || branch === 'master',
  }
}

async function refresh($: Api) {
  const ctx = await readContext($)
  await update($, ctxAtom, () => ctx)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const result = await next(e)
    await refresh($)
    return result
  })

  on('turn.complete', async ($, e, next) => {
    const result = await next(e)
    await refresh($)
    return result
  })

  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    const result = await next(e)
    await refresh($)
    return result
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const ctx = await read($, ctxAtom)
    if (ctx === null || e.props.hasSurvey) return next(e)

    const { Box, Text } = $.ui.resolve(e)

    return (
      <Box gap="sm">
        <Text color={COLOR.muted}>{ctx.repo}</Text>
        <Text color={ctx.isDefaultBranch ? COLOR.danger : COLOR.branch}>
          ⎇ {ctx.branch}
          {ctx.isDefaultBranch ? ' (rama por defecto)' : ''}
        </Text>
        {ctx.ticket !== null ? <Text color={COLOR.ticket}>{ctx.ticket}</Text> : null}
        {ctx.dirty > 0 ? <Text color={COLOR.dirty}>±{ctx.dirty}</Text> : null}
        {ctx.isWorktree ? <Text color={COLOR.worktree}>worktree</Text> : null}
      </Box>
    )
  })
}
