import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'

const DAY = 86_400_000
const alice = person()
const TOML = `${membersOf({ alice })}[roles.member]\nmembers = ["alice"]\n`

describe.each([['on Cloudflare', CloudflareHouse], ['on a machine of its own', SelfHostedHouse]])('a schedule %s', (_, House) => {
  const house = new House(fileURLToPath(new URL('fixture/nights', import.meta.url)), { STRIPE_KEY: 'key' })
  const shelf = async () => [...(await house.run('shelf', alice, 'arg=all'))[1].matchAll(/^title=(.+)$/gm)].map(([, what]) => what)

  beforeAll(() => house.start(TOML))
  afterAll(() => house.stop())

  it('runs once after a night that the server was away, as the spot, with only what its role names', async () => {
    await vi.waitFor(async () => expect(await house.lines()).toBe(1), { timeout: 5000 })
    expect(await shelf()).toEqual([])
    await house.start(TOML, 2 * DAY)
    await vi.waitFor(async () => expect(await shelf()).toHaveLength(3), { timeout: 10_000, interval: 100 })
    const [ran, refused, job] = await shelf()
    expect(ran).toMatch(/^0 2 \* \* \* by spot:report, (2[3-9]|[34]\d) h late$/)
    expect([refused, job]).toEqual(["You can't run shelf.clear on this server.", 'job of spot:report'])
    await house.start(TOML)
    expect(await shelf()).toEqual([])
  })

  it("can't be run by a person who calls its word", async () => {
    expect(await house.run('report', alice, 'arg=schedule')).toEqual([403, JSON.stringify({ error: "You can't run report.schedule on this server." })])
  })
})
