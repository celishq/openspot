import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { type Person, person, request } from '../../src/testing/person.ts'
import { House } from './house.ts'

const [alice, bob, maria, omar, lea] = [person(), person(), person(), person(), person()]
const MEMBERS = `[members]\nalice = "${alice.events[0].id}"\nbob = "${bob.events[0].id}"\nmaria = "${maria.events[0].id}"\nomar = "${omar.events[0].id}"\nlea = "${lea.events[0].id}"\n`
const toml = (support = '"alice", "bob"') => `${MEMBERS}[roles.support]\nmembers = [${support}]\n[roles.manager]\nmembers = ["maria", "omar"]\n[roles.approver]\nmembers = ["lea"]\ncan = ["support.approve-refund"]\n`

describe('a refund of $80, which another person approves', () => {
  const house = new House(fileURLToPath(new URL('../fixture/shop', import.meta.url)))

  const ask = async (order: string, who: Person = alice): Promise<string> => {
    const [status, frame] = await house.run('support', who, 'arg=refund', `input.order=${order}`)
    expect([status, frame]).toEqual([200, expect.stringContaining('title=Refund of $80\ndetail=Waiting for approval')])
    return /^item=(.+)$/m.exec(frame)?.[1] ?? ''
  }
  const page = async (id: string, who: Person) => (await house.run('support', who, 'arg=show', `input.openspot.route=job/${id}`))[1]
  const answer = (id: string, who: Person, says: string, ...more: string[]) =>
    house.run('support', who, 'arg=approve-refund', `input.openspot.route=job/${id}`, `input.openspot.item.data.answer=${says}`, 'input.openspot.item.data.round=1', ...more)
  const refundsOf = (order: string) => house.refunds.filter(({ body }) => body.includes(`charge=${order}&`))

  beforeAll(() => house.start(toml()))
  afterAll(() => house.stop())

  it('waits through a restart, runs once after a manager approves, and counts one answer', async () => {
    const id = await ask('ch_restart')
    expect(await page(id, maria)).toContain('data.answer=approve')
    await house.start(toml())
    expect(refundsOf('ch_restart')).toEqual([])
    const [status, frame] = await answer(id, maria, 'approve')
    expect([status, frame]).toEqual([200, expect.stringContaining('detail=Done')])
    expect(frame).toContain('title=Answered by\ndetail=maria')
    expect(await answer(id, omar, 'approve')).toEqual([409, JSON.stringify({ error: 'maria answered this request already.' })])
    await house.start(toml())
    expect(await page(id, alice)).toContain('detail=Done')
    expect(refundsOf('ch_restart')).toEqual([{ body: 'charge=ch_restart&amount=8000&metadata%5Bby%5D=alice', key: `${id}.refund.1` }])
  })

  it('is paid once when its signed request is copied', async () => {
    const signed = request('POST', '/spots/support', 'arg=refund\ninput.order=ch_copy\ninput.amount=20\n', alice)
    expect((await house.send(signed))[0]).toBe(200)
    expect(await house.send(signed)).toEqual([409, JSON.stringify({ error: 'This request was used already. Look at what it did, then try again.' })])
    expect(refundsOf('ch_copy')).toHaveLength(1)
  })

  it("can't be skipped by a call of Stripe itself", async () => {
    for (const who of [alice, maria]) expect((await house.run('stripe', who, 'arg=refund', 'input.order=ch_direct', 'input.amount=80'))[0]).toBe(404)
    expect(refundsOf('ch_direct')).toEqual([])
  })

  it("can't be approved by the person who asked, nor by one whose role doesn't name the approval, nor unseen", async () => {
    const id = await ask('ch_own')
    expect(await page(id, alice)).not.toContain('data.answer=approve')
    expect(await answer(id, alice, 'approve')).toEqual([403, JSON.stringify({ error: "You can't answer your own request." })])
    expect((await answer(id, bob, 'approve'))[0]).toBe(404)
    expect((await page(id, bob))).toContain('This request is gone.')
    const own = await ask('ch_manager', maria)
    expect((await answer(own, maria, 'approve'))[0]).toBe(403)
    expect((await house.run('support', maria, 'arg=approve-refund', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve'))[0]).toBe(409)
    expect([...refundsOf('ch_own'), ...refundsOf('ch_manager')]).toEqual([])
  })

  it('shows the asker why it was rejected, and asks the manager for that reason', async () => {
    const id = await ask('ch_no')
    expect((await answer(id, maria, 'reject'))[1]).toContain('field=reason')
    expect((await house.run('support', maria, 'arg=approve-refund', `input.openspot.route=job/${id}`, 'input.reason=Too late'))[1]).toContain('detail=Rejected')
    expect(await page(id, alice)).toContain('title=Reason\ndetail=Too late')
    expect(refundsOf('ch_no')).toEqual([])
  })

  it('can be withdrawn by the asker alone', async () => {
    const id = await ask('ch_back')
    expect((await answer(id, maria, 'withdraw'))[0]).toBe(409)
    expect((await answer(id, alice, 'withdraw'))[1]).toContain('detail=Withdrawn')
    expect((await answer(id, maria, 'approve'))[0]).toBe(409)
    expect(refundsOf('ch_back')).toEqual([])
  })

  it('is the same request when it is asked again, with the same deadline', async () => {
    const id = await ask('ch_again')
    const before = await page(id, alice)
    expect(await ask('ch_again')).toBe(id)
    expect(await page(id, alice)).toBe(before)
    expect(before).toMatch(/title=Expires\ndetail=\d{4}-/)
  })

  it('leads to what waits from the spot, for the asker and the manager', async () => {
    await ask('ch_list')
    for (const who of [alice, maria]) expect((await house.run('support', who, 'arg=show'))[1]).toMatch(/item=jobs\ntitle=Waiting \(\d+\)/)
    expect((await house.run('support', bob, 'arg=show'))[1]).not.toContain('Waiting')
    expect((await house.run('support', maria, 'arg=show', 'input.openspot.route=jobs'))[1]).toContain('title=Refund of $80')
  })

  it('opens on what waits for a person who may only approve', async () => {
    const id = await ask('ch_lea')
    const [status, frame] = await house.run('support', lea, 'arg=show')
    expect([status, frame]).toEqual([200, expect.stringContaining(`item=${id}`)])
    expect((await answer(id, lea, 'approve'))[1]).toContain('title=Answered by\ndetail=lea')
    expect((await house.run('support', lea, 'arg=refund', 'input.order=ch_lea2'))[0]).toBe(403)
  })

  it("doesn't run for an asker who lost their role while it waited, and says so", async () => {
    const id = await ask('ch_left')
    await house.start(toml('"bob"'))
    const [, frame] = await answer(id, maria, 'approve')
    expect(frame).toContain("detail=alice can't run support.refund on this server any more.")
    expect(refundsOf('ch_left')).toEqual([])
  })
})
