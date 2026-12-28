import { type ChildProcess, spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { createServer } from 'node:net'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'
import { afterAll, beforeAll, expect, it, vi } from 'vitest'
import { writeWorker } from '../../src/build/worker.ts'
import { authorization } from '../../src/nostr/http.ts'
import { type Person, person } from '../../src/testing/person.ts'

const { default: workerd } = createRequire(import.meta.url)('workerd') as { default: string }
const at = (path: string) => fileURLToPath(new URL(path, import.meta.url))
const temp = mkdtempSync(join(tmpdir(), 'openspot-workerd-'))
const [alice, maria] = [person(), person()]
let origin: string
let child: ChildProcess | undefined
let said = ''

async function freePort(): Promise<number> {
  const probe = createServer().listen(0, 'localhost')
  await once(probe, 'listening')
  const { port } = probe.address() as { port: number }
  probe.close()
  return port
}

async function start(): Promise<void> {
  child = spawn(workerd, ['serve', temp, '--experimental', '--data-dir', join(temp, 'data'), '--socket-addr', `http=localhost:${new URL(origin).port}`])
  child.stderr?.on('data', (chunk) => {
    said += chunk
  })
  await vi.waitFor(async () => expect((await fetch(`${origin}/spots`)).status, said).toBe(200), { timeout: 10_000, interval: 100 })
}

async function stop(): Promise<void> {
  if (!child || child.exitCode !== null) return
  child.kill('SIGKILL')
  await once(child, 'exit')
}

async function run(who: Person, ...lines: string[]): Promise<string> {
  const [url, body] = [`${origin}/spots/tasks`, `${lines.join('\n')}\n`]
  return (await fetch(url, { method: 'POST', body, headers: { authorization: authorization(who.key, url, 'POST', body, undefined, who.events) } })).text()
}

beforeAll(async () => {
  origin = `http://localhost:${await freePort()}`
  const more = join(temp, 'more.toml')
  writeFileSync(more, `[members]\nalice = "${alice.events[0].id}"\nmaria = "${maria.events[0].id}"\n[roles.member]\nmembers = ["alice", "maria"]\n`)
  writeWorker(at('fixture/tasks'), join(temp, 'source'), [more])
  await build({ entryPoints: [join(temp, 'source/index.ts')], bundle: true, format: 'esm', target: 'es2022', external: ['cloudflare:*', 'node:*'], outfile: join(temp, 'index.js') })
  writeFileSync(join(temp, 'wrangler.json'), JSON.stringify({
    name: 'tasks', main: 'index.js', compatibility_date: '2026-06-01',
    durable_objects: { bindings: [{ name: 'ACCOUNTS', class_name: 'KnownAccount' }, { name: 'JOB_RECORDS', class_name: 'JobRecords' }] },
    migrations: [{ tag: 'v1', new_sqlite_classes: ['KnownAccount', 'JobRecords'] }],
    workflows: [{ name: 'jobs', binding: 'JOBS', class_name: 'Job' }],
  }))
  await start()
})
afterAll(async () => {
  await stop()
  rmSync(temp, { recursive: true, force: true })
})

it('goes on in workerd alone, with no Cloudflare, after the process is killed while it waits', async () => {
  const id = /^item=(.+)$/m.exec(await run(alice, 'arg=go', 'input.job=twice'))?.[1]
  const agree = (round: number) => run(maria, 'arg=agree', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve', `input.openspot.item.data.round=${round}`)
  const page = () => run(alice, 'arg=show', `input.openspot.route=job/${id}`)
  expect(await page(), said).toContain('detail=first')
  await stop()
  await expect(fetch(origin)).rejects.toThrow()
  await start()
  await agree(1)
  await vi.waitFor(async () => expect(await page(), said).toContain('detail=second'), { timeout: 8000, interval: 200 })
  expect(await agree(2)).toContain('detail=Done')
})
