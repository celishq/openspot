import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, expect, it, vi } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { Workerd } from '../workerd.ts'

const [alice, maria] = [person(), person()]
const server = new Workerd()
const start = () => server.start('wrangler.json', JSON.stringify({
  name: 'tasks', main: 'index.js', compatibility_date: '2026-06-01',
  durable_objects: { bindings: [{ name: 'ACCOUNTS', class_name: 'KnownAccount' }, { name: 'JOB_RECORDS', class_name: 'JobRecords' }] },
  migrations: [{ tag: 'v1', new_sqlite_classes: ['KnownAccount', 'JobRecords'] }],
  workflows: [{ name: 'jobs', binding: 'JOBS', class_name: 'Job' }],
}))

beforeAll(async () => {
  await server.build(fileURLToPath(new URL('fixture/tasks', import.meta.url)), `${membersOf({ alice, maria })}[roles.member]\nmembers = ["alice", "maria"]\n`)
  await start()
})
afterAll(() => server.stop())

it('goes on in workerd alone, with no Cloudflare, after the process is killed while it waits', async () => {
  const id = /^item=(.+)$/m.exec(await server.run('tasks', alice, 'arg=go', 'input.job=twice'))?.[1]
  const agree = (round: number) => server.run('tasks', maria, 'arg=agree', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve', `input.openspot.item.data.round=${round}`)
  const page = () => server.run('tasks', alice, 'arg=show', `input.openspot.route=job/${id}`)
  expect(await page(), server.said).toContain('detail=first')
  await server.kill()
  await expect(fetch(server.origin)).rejects.toThrow()
  await start()
  await agree(1)
  await vi.waitFor(async () => expect(await page(), server.said).toContain('detail=second'), { timeout: 8000, interval: 200 })
  expect(await agree(2)).toContain('detail=Done')
})
