import { createHash, createHmac } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'

const alice = person()
const TOML = `${membersOf({ alice })}[roles.member]\nmembers = ["alice"]\n`
const PATH = '/spots/orders/webhook'

describe.each([['on Cloudflare', CloudflareHouse], ['on a machine of its own', SelfHostedHouse]])('a webhook %s', (_, House) => {
  const house = new House(fileURLToPath(new URL('fixture/nights', import.meta.url)), { STRIPE_KEY: 'key' })
  const shelf = async () => [...(await house.run('shelf', alice, 'arg=all'))[1].matchAll(/^title=(.+)$/gm)].map(([, what]) => what)
  const send = async (event: Record<string, unknown> | string, key = 'key') => {
    const body = typeof event === 'string' ? event : JSON.stringify(event)
    const answer = await house.call(PATH, { method: 'POST', body, headers: { signature: createHmac('sha256', key).update(body).digest('hex') } })
    return { status: answer.status, text: await answer.text(), headers: answer.headers }
  }

  beforeAll(() => house.start(TOML))
  afterAll(() => house.stop())

  it('acts once on an event that is sent twice, also at once and after a restart', async () => {
    const event = { id: 'evt_1', type: 'first' }
    for (const { status, text } of await Promise.all([send(event), send(event)])) expect([status, text]).toEqual([200, ''])
    await vi.waitFor(async () => expect(await shelf()).toEqual(['first by spot:orders']), { timeout: 5000, interval: 100 })
    expect((await send(event)).status).toBe(200)
    await send({ id: 'evt_2', type: 'first' })
    await vi.waitFor(async () => expect(await shelf()).toHaveLength(2), { timeout: 5000, interval: 100 })
    await house.start(TOML)
    expect((await send(event)).status).toBe(200)
    await send({ id: 'evt_3', type: 'next' })
    await vi.waitFor(async () => expect(await shelf()).toEqual(['next by spot:orders']), { timeout: 5000, interval: 100 })
  })

  it('does an event whose job the server stopped before it began, when it comes again', async () => {
    const [id, before] = ['evt_stopped', await shelf()]
    const job = `once-${createHash('sha256').update(JSON.stringify(['orders', 'paid', id])).digest('hex')}`
    const record = { id: job, spot: 'orders', name: 'paid', title: 'Paid', action: 'webhook', asker: 'spot:orders', input: '{"type":"stopped"}' }
    expect((await send({ id, type: 'stopped', record })).status).toBe(200)
    await vi.waitFor(async () => expect(await shelf()).toEqual([...before, 'stopped by spot:orders']), { timeout: 5000, interval: 100 })
  })

  it('does nothing for a wrong signature, and says so', async () => {
    const before = await shelf()
    const { status, text } = await send({ id: 'evt_4', type: 'forged' }, 'other')
    expect([status, text, await shelf()]).toEqual([401, 'Wrong signature', before])
  })

  it('gets the request as it came, of any method, and answers text or JSON alone', async () => {
    const asked = await house.call(`${PATH}?challenge=abc`)
    expect([asked.status, await asked.text()]).toEqual([200, 'abc'])
    const odd = '{ "type":"json",  "id":"é\\u00e9" }'
    const { status, text, headers } = await send(odd)
    expect([status, JSON.parse(text), headers.get('set-cookie'), headers.get('x-hook-secret')]).toEqual([202, { got: 'éé', size: odd.length }, null, 's1'])
    const page = await send({ type: 'page' })
    expect([page.status, page.text, page.headers.get('set-cookie')]).toEqual([500, JSON.stringify({ error: 'The spot failed.' }), null])
  })

  it('keeps why it broke to itself, but gives the words of a refusal', async () => {
    const [broken, closed] = [await send({ type: 'broken' }), await send({ type: 'closed' })]
    expect([broken.status, broken.text]).toEqual([500, JSON.stringify({ error: 'The spot failed.' })])
    expect([closed.status, closed.text]).toEqual([429, JSON.stringify({ error: 'Come back later.' })])
  })

  it('takes a body of 2 MB, and refuses a larger one', async () => {
    const sized = (size: number) => JSON.stringify({ type: 'json', id: '' }).replace('""', `"${'a'.repeat(size - 23)}"`)
    expect(Buffer.byteLength(sized(2 * 1024 * 1024))).toBe(2 * 1024 * 1024)
    expect((await send(sized(2 * 1024 * 1024))).status).toBe(202)
    const large = await send(sized(2 * 1024 * 1024 + 1))
    expect([large.status, large.text]).toEqual([413, JSON.stringify({ error: 'The body is over 2 MB.' })])
  })

  it('is no address of a spot that hears none, and no word for a person', async () => {
    for (const spot of ['shelf', 'nope']) expect((await house.call(`/spots/${spot}/webhook`, { method: 'POST', body: '{}' })).status).toBe(404)
    expect((await house.run('orders', alice, 'arg=webhook'))[0]).toBe(403)
  })
})
