import { createHmac } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'

const [alice, maria] = [person(), person()]
const TOML = `${membersOf({ alice, maria })}[roles.member]\nmembers = ["alice"]\n[roles.lead]\nmembers = ["maria"]\n`

describe('the automatic runs of a spot', () => {
  const house = new CloudflareHouse(fileURLToPath(new URL('fixture/nights', import.meta.url)))
  const open = async (spot: string, who = maria, route = '') => (await house.run(spot, who, 'arg=show', ...(route ? [`input.openspot.route=${route}`] : [])))[1]
  const send = async (event: Record<string, unknown>, key = 'key') => {
    const body = JSON.stringify(event)
    await house.call('/spots/orders/webhook', { method: 'POST', body, headers: { signature: createHmac('sha256', key).update(body).digest('hex') } })
  }
  const routeOf = (list: string, row: RegExp) => /route push (automatic\/run\/\S+)/.exec(list.split('\n\n').find((block) => row.test(block)) ?? '')?.[1] ?? ''

  beforeAll(() => house.start(TOML))
  afterAll(() => house.stop())

  it('are the first sheet of a spot that shows nothing else, with its set times', async () => {
    const list = await open('report')
    expect(list).toContain('title=Automatic Runs')
    expect(list).toMatch(/section=Set times\ntitle=0 2 \* \* \*\ndetail=Next at \d{4}-\d\d-\d\d 02:00\n/)
    expect(await open('report', maria, 'automatic/time/0')).toContain('detail=Europe/Berlin')
  })

  it('has a run start at once for the member who presses Run Now, whom it names', async () => {
    const [status, sheet] = await house.run('report', maria, 'arg=press', 'input.openspot.route=automatic/time/0', 'input.openspot.item.data.cron=0 2 * * *')
    expect([status, sheet]).toEqual([200, expect.stringContaining('title=Started by\ndetail=maria')])
    expect((await house.run('report', maria, 'arg=press', 'input.openspot.route=automatic/time/0', 'input.openspot.item.data.cron=1 1 * * *'))[0]).toBe(404)
    await vi.waitFor(async () => {
      const run = await open('report', maria, routeOf(await open('report'), /section=Last runs/))
      expect(run).toContain('detail=Done')
      expect(run).toContain('section=Jobs')
    }, { timeout: 5000, interval: 100 })
  })

  it('say why one failed: its own error, an answer that refuses, or a job that it started', async () => {
    await send({ type: 'broken' })
    await send({ id: 'evt_a', type: 'forged' }, 'other')
    await send({ id: 'evt_b', type: 'unpaid' })
    await vi.waitFor(async () => expect(await open('orders', maria, 'automatic')).toMatch(/detail=Failed · .+ · The bank said no\./), { timeout: 5000, interval: 100 })
    const list = await open('orders', maria, 'automatic')
    expect(list).toMatch(/detail=Failed · .+ · The key is sk_1\./)
    expect(list).toMatch(/detail=Refused · .+ · Wrong signature/)
    const run = await open('orders', maria, routeOf(list, /The bank said no/))
    expect(run).toContain('title=Why\ndetail=The bank said no.')
    const job = /route push (job\/\S+)/.exec(run)?.[1]
    const sheet = await open('orders', maria, job)
    const [, started] = /title=Started\ndetail=(.+)/.exec(run) ?? []
    expect(started).toMatch(/^\d{4}-\d\d-\d\d \d\d:\d\d$/)
    expect(/title=Asked\ndetail=(.+)/.exec(sheet)?.[1].slice(0, 13)).toBe(started.slice(0, 13))
    expect(sheet).toContain('title=Why it failed\ndetail=The bank said no.')
    expect(sheet).not.toContain('button=')
  })

  it('are seen only by a member whose role names the word itself', async () => {
    expect(await open('orders')).toMatch(/item=automatic-runs\ntitle=Automatic Runs\ndetail=Failed · /)
    expect(await open('orders', alice)).not.toContain('Automatic Runs')
    for (const route of ['automatic', 'automatic/run/x', 'automatic/time/0']) expect((await house.run('orders', alice, 'arg=show', `input.openspot.route=${route}`))[0]).toBe(403)
    expect((await house.run('report', alice, 'arg=press', 'input.openspot.route=automatic/time/0', 'input.openspot.item.data.cron=0 2 * * *'))[0]).toBe(403)
    const job = /route push (job\/\S+)/.exec(await open('orders', maria, routeOf(await open('orders', maria, 'automatic'), /The bank said no/)))?.[1]
    expect((await house.run('orders', alice, 'arg=show', `input.openspot.route=${job}`))[0]).toBe(404)
  })
})
