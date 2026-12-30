import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import { Client } from 'pg'
import { membersOf, type Person, person } from '../../src/testing/person.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'

const { POSTGRES_URL = '' } = process.env
const [alice, maria] = [person(), person()]
const TOML = `${membersOf({ alice, maria })}[roles.member]\nmembers = ["alice", "maria"]\n`
const team = (SHOP: string) => new SelfHostedHouse(fileURLToPath(new URL('fixture/team', import.meta.url)), { DESK_KEY: 'key', SHOP })

describe.skipIf(!POSTGRES_URL)('a spot with a database, on a machine of its own', () => {
  const shop = new Client({ connectionString: POSTGRES_URL })
  const house = team(POSTGRES_URL)
  const run = async (who: Person, ...lines: string[]) => (await house.run('orders', who, ...lines))[1]

  beforeAll(async () => {
    await shop.connect()
    await shop.query('drop table if exists openspot_test_orders')
    await shop.query("create table openspot_test_orders (id serial primary key, email text, state text default 'paid')")
    await house.start(TOML)
  })
  afterAll(async () => {
    await house.stop()
    await shop.query('drop table openspot_test_orders')
    await shop.end()
  })

  it('writes and reads values that never become SQL, many at once', async () => {
    const emails = ["o'hara@example.com", "'); drop table openspot_test_orders; --", 'maria@example.com']
    const added = await Promise.all(emails.map((email) => run(alice, 'arg=add', `input.email=${email}`)))
    for (const [index, email] of emails.entries()) expect(added[index]).toContain(`title=${email}`)
    const found = await run(alice, 'arg=find', ...emails.slice(0, 2).map((email) => `input.emails=${email}`))
    expect([...found.matchAll(/^title=(.*)$/gm)].map(([, email]) => email).sort()).toEqual(emails.slice(0, 2).sort())
  })

  it('goes on with a job that writes to it, after a crash while the job waits', async () => {
    await run(alice, 'arg=add', 'input.email=refund@example.com')
    const id = /^item=(.+)$/m.exec(await run(alice, 'arg=refund', 'input.email=refund@example.com'))?.[1]
    await house.start(TOML)
    expect(await run(maria, 'arg=approve', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve', 'input.openspot.item.data.round=1')).toContain('detail=Done')
    expect(await run(alice, 'arg=find', 'input.emails=refund@example.com')).toContain('detail=refunded')
  })

  it("says what is wrong in the database's own words, and refuses a query that is no template", async () => {
    expect(await run(alice, 'arg=break')).toContain('error=relation "openspot_test_nothing" does not exist')
    expect(await run(alice, 'arg=paste', "input.email=' or true --")).toContain('error=env.sql.shop takes a template')
  })

  it('leaves no connection open', async () => {
    await vi.waitFor(async () => expect((await shop.query('select count(*)::int as open from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid()')).rows).toEqual([{ open: 0 }]), { timeout: 5000 })
  })
})

it("says that a database doesn't answer", async () => {
  const house = team('postgres://shop:secret@127.0.0.1:1/shop')
  try {
    await house.start(TOML)
    expect((await house.run('orders', alice, 'arg=add', 'input.email=a@example.com'))[1]).toMatch(/^error=The database shop didn't answer: /m)
  } finally {
    await house.stop()
  }
})
