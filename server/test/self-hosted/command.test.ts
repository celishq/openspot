import { execFileSync, spawn } from 'node:child_process'
import { once } from 'node:events'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:net'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'

const at = (path: string) => fileURLToPath(new URL(path, import.meta.url))
let folder: string

function command(...words: string[]) {
  const child = spawn(process.execPath, [at('../../src/command.ts'), ...words], { cwd: folder })
  const said = { text: '' }
  for (const stream of [child.stdout, child.stderr]) stream.on('data', (chunk) => {
    said.text += chunk
  })
  return { child, said, ended: once(child, 'close').then(([code]) => code as number) }
}

beforeEach(() => {
  folder = mkdtempSync(join(tmpdir(), 'openspot-command-'))
  cpSync(at('fixture/team'), folder, { recursive: true })
  rmSync(join(folder, 'spots/orders.spot'), { recursive: true })
  writeFileSync(join(folder, 'server.toml'), '[roles.anyone]\ncan = ["desk"]\n[settings.desk]\nkey = { env = "DESK_KEY" }\n')
  writeFileSync(join(folder, '.env'), 'DESK_KEY=from the file\n')
})
afterEach(() => rmSync(folder, { recursive: true, force: true }))

it('starts the server of the folder with the variables of its .env, says where, and ends well when it is asked to', async () => {
  const { child, said, ended } = command('start', '--listen', '127.0.0.1:0')
  const origin = () => /listens at (127\.0\.0\.1:\d+)\./.exec(said.text)?.[1]
  await vi.waitFor(() => expect(origin(), said.text).toBeDefined(), { timeout: 5000 })
  const answer = await fetch(`http://${origin()}/spots/desk`, { method: 'POST', body: 'arg=ring\n' })
  expect(await answer.text()).toContain('title=from the file')
  child.kill('SIGTERM')
  expect(await ended).toBe(0)
})

it('ends with a failure that says why when the system kills its server', async () => {
  const { child, said, ended } = command('start', '--listen', '127.0.0.1:0')
  await vi.waitFor(() => expect(said.text).toContain('listens at'), { timeout: 5000 })
  process.kill(Number(execFileSync('pgrep', ['-P', String(child.pid), '-f', 'workerd serve'], { encoding: 'utf8' })), 'SIGKILL')
  expect(await ended).toBe(1)
  expect(said.text).toContain('The server stopped by itself: workerd ended with SIGKILL.')
})

it('ends with what went wrong when its address is taken', async () => {
  const taken = createServer().listen(0, '127.0.0.1')
  await once(taken, 'listening')
  const { port } = taken.address() as { port: number }
  const { said, ended } = command('start', '--listen', `127.0.0.1:${port}`)
  expect(await ended).toBe(1)
  expect(said.text).toMatch(/workerd ended before it listened: .*in use/is)
  taken.close()
})

it('says how to use it for a word or an option that it does not know', async () => {
  for (const words of [[], ['stop'], ['build', '--listen', 'localhost:1'], ['start', '--port', '1']]) expect(await command(...words).ended).toBe(64)
})
