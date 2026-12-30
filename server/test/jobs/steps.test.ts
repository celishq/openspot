import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'

const [alice, maria, gus] = [person(), person(), person()]
const TOML = `${membersOf({ alice, maria, gus })}[roles.member]\nmembers = ["alice", "maria"]\n[roles.guest]\nmembers = ["gus"]\n`

describe.each([['on Cloudflare', CloudflareHouse], ['on a machine of its own', SelfHostedHouse]])('a job %s', (_, House) => {
  const house = new House(fileURLToPath(new URL('fixture/tasks', import.meta.url)))
  const start = async (job: string) => /^item=(.+)$/m.exec((await house.run('tasks', alice, 'arg=go', `input.job=${job}`))[1])?.[1] ?? ''
  const page = async (id: string, who = alice) => (await house.run('tasks', who, 'arg=show', `input.openspot.route=job/${id}`))[1]
  const agree = (id: string, round: number) => house.run('tasks', maria, 'arg=agree', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve', `input.openspot.item.data.round=${round}`)
  const sent = async (job: string) => [...(await house.run('tasks', alice, 'arg=sent', `input.job=${job}`))[1].matchAll(/^title=(.+)$/gm)].map(([, call]) => call)

  beforeAll(() => house.start(TOML))
  afterAll(() => house.stop())

  it('expires with no answer, and does nothing more though its code goes on', async () => {
    const id = await start('lapses')
    await vi.waitFor(async () => expect(await page(id)).toContain('detail=Expired with no answer'), { timeout: 10_000, interval: 300 })
    expect((await agree(id, 1))[0]).toBe(409)
    expect(await sent('lapses')).toEqual([])
  })

  it('runs a part that failed again with the same id, until it is done', async () => {
    const id = await start('retries')
    await vi.waitFor(async () => expect(await page(id)).toContain('detail=Done'), { timeout: 20_000, interval: 300 })
    const calls = await sent('retries')
    expect(calls).toEqual([`${id}.send`, `${id}.send`])
  })

  it('stops at a part that refuses, and says why in its own words', async () => {
    const shown = await page(await start('refuses'))
    expect(shown).toContain('detail=Failed')
    expect(shown).toContain('detail=The order is closed.')
    expect(await sent('refuses')).toHaveLength(1)
  })

  it('goes on for a person who may start it only through another spot', async () => {
    expect((await house.run('tasks', gus, 'arg=go', 'input.job=once'))[0]).toBe(404)
    expect((await house.run('desk', gus, 'arg=once'))[0]).toBe(200)
    await vi.waitFor(async () => expect(await sent('once')).toHaveLength(1), { timeout: 5000, interval: 100 })
  })

  it('has one part of each name, since the id of a part comes from its name', async () => {
    expect(await page(await start('twins'))).toContain('detail=The job twins has two parts named send.')
    expect(await sent('twins')).toHaveLength(1)
  })

  it('asks only for an action that the spot declares', async () => {
    expect(await page(await start('unnamed'))).toContain('detail=tasks declares no action nobody')
  })

  it('says how to write a time that it cannot read', async () => {
    expect(await page(await start('never'))).toContain('detail=expires takes a time such as 90s, 10m or 24h, and got 24 hours.')
  })

  it('takes no approval of what it asked before for what it asks now', async () => {
    const id = await start('twice')
    expect((await agree(id, 1))[0]).toBe(200)
    await vi.waitFor(async () => expect(await page(id)).toContain('detail=second'))
    expect(await agree(id, 1)).toEqual([409, JSON.stringify({ error: 'This request changed. Look at it again.' })])
    expect((await agree(id, 2))[1]).toContain('detail=Done')
  })

  it('goes on after the server starts again while it waits', async () => {
    const id = await start('twice')
    expect(await page(id)).toContain('detail=first')
    await house.start(TOML)
    expect((await agree(id, 1))[0]).toBe(200)
    await vi.waitFor(async () => expect(await page(id)).toContain('detail=second'), { timeout: 8000, interval: 200 })
    expect((await agree(id, 2))[1]).toContain('detail=Done')
  })
})
