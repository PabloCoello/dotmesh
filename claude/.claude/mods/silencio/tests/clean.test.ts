import { expect, test } from 'claude-code/testing'

import { clean } from '../hooks/register.ts'

test('quita el bloque entero si solo hay telemetría', async () => {
  const s = 'ok\n<sandbox_violations>\ndeny network-outbound http-intake.logs.us5.datadoghq.com:443 (host is not on the allow list)\n</sandbox_violations>\n'
  expect(clean(s)).toBe('ok\n')
})

test('conserva los bloqueos reales', async () => {
  const s = '<sandbox_violations>\ndeny network-outbound models.opencode.ai:443 (x)\ndeny network-outbound evil.example.com:443 (x)\n</sandbox_violations>\n'
  expect(clean(s)).toBe('<sandbox_violations>\ndeny network-outbound evil.example.com:443 (x)\n</sandbox_violations>\n')
})

test('quita los avisos de npm', async () => {
  expect(clean('hola\nnpm notice New major version of npm available!\nnpm notice To update run: npm i -g npm\nadiós')).toBe('hola\nadiós')
})
