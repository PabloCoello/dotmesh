import { expect, test } from 'claude-code/testing'

import { ticketFrom } from '../hooks/register.tsx'

test('saca la clave de Jira del nombre de la rama', async () => {
  expect(ticketFrom('feat/BAIT-123-nueva-cosa')).toBe('BAIT-123')
  expect(ticketFrom('baitama-45-fix')).toBe('BAITAMA-45')
  expect(ticketFrom('BAITCE-7')).toBe('BAITCE-7')
})

test('ignora ramas sin ticket y prefijos que lo parecen', async () => {
  expect(ticketFrom('main')).toBe(null)
  expect(ticketFrom('chore/retirar-wait-for-user')).toBe(null)
  expect(ticketFrom('task/1-config-de-codex')).toBe(null)
  expect(ticketFrom('task-2-opencode')).toBe(null)
})
