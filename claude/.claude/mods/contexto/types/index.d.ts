export type RepoContext = {
  repo: string
  branch: string
  ticket: string | null
  dirty: number
  isWorktree: boolean
  isDefaultBranch: boolean
}

declare module 'claude-code' {
  interface PluginState {
    contexto: { ctx: RepoContext | null }
  }
}
