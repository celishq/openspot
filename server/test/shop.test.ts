import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { authorization } from '../src/nostr/http.ts'
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'
import { ServerFolder } from '../src/build/server-folder.ts'
import type { server } from '../src/server.ts'
import { membersOf, type Person, person, request } from '../src/testing/person.ts'

type Worker = ReturnType<typeof server>

const temp = mkdtempSync(join(tmpdir(), 'openspot-api-'))
const [alice, victor, stranger] = [person(), person(), person()]
const base = { STRIPE_KEY: 'key', ACCOUNTS: { idFromName: (id: string) => id, get: () => ({ holds: async () => true, takes: async () => true }) }, JOB_RECORDS: { idFromName: (id: string) => id, get: () => ({ waiting: async () => [], recent: async () => [] }) } }
const env = base as never

describe('a server of Support, which binds Stripe', () => {
  let worker: Worker
  let asked: { url: string; key: string | undefined; body: string }[]
  let once: (string | null)[]
  let amount: number

  const run = async (spot: string, body: string, who?: Person): Promise<[number, string]> => {
    const answer = await worker.fetch(request('POST', `/spots/${spot}`, body, who), env)
    return [answer.status, await answer.text()]
  }

  const lines = (spy: ReturnType<typeof vi.spyOn>): Record<string, unknown>[] => spy.mock.calls.map(([line]: unknown[]) => JSON.parse(String(line)))

  beforeAll(async () => {
    const members = join(temp, 'members.toml')
    writeFileSync(members, `${membersOf({ alice, victor })}[roles.support]\nmembers = ["alice"]\n[roles.viewer]\nmembers = ["victor"]\n`)
    worker = (await import(new ServerFolder(fileURLToPath(new URL('fixture/shop', import.meta.url)), [members]).writeWorker(join(temp, 'worker')))).default
  })
  beforeEach(() => {
    asked = []
    once = []
    amount = 4000
    vi.stubGlobal('fetch', async (url: string, init: RequestInit) => {
      asked.push({ url, key: new Headers(init.headers).get('authorization') ?? undefined, body: String(init.body ?? '') })
      if (init.body) once.push(new Headers(init.headers).get('idempotency-key'))
      return Response.json(url.endsWith('/refunds') ? { status: 'succeeded' } : { amount })
    })
  })
  afterEach(() => vi.unstubAllGlobals())
  afterAll(() => rmSync(temp, { recursive: true, force: true }))

  it('names the member who signed the list of the spots, and no one else', async () => {
    const named = async (who?: Person) => (await worker.fetch(request('GET', '/spots', null, who), env)).headers.get('openspot-member')
    expect([await named(alice), await named(stranger), await named()]).toEqual(['alice', null, null])
    const altered = request('GET', '/spots', null, alice)
    altered.headers.set('authorization', altered.headers.get('authorization')?.replace(/.{8}$/, 'AAAAAAAA') ?? '')
    expect((await worker.fetch(altered, env)).headers.get('openspot-member')).toBeNull()
  })

  it('refunds through Stripe as Alice, with the key that only Stripe reads', async () => {
    expect(await run('support', 'arg=refund\ninput.order=ch_1\n', alice)).toEqual([200, 'item=ch_1\ntitle=Refund of $40\ndetail=succeeded\n'])
    expect(asked).toEqual([
      { url: 'https://api.stripe.com/v1/charges/ch_1', key: 'Bearer key', body: '' },
      { url: 'https://api.stripe.com/v1/refunds', key: 'Bearer key', body: 'charge=ch_1&amount=4000&metadata%5Bby%5D=alice' },
    ])
  })

  it('gives each request a key of its own, also for the same words', async () => {
    for (const _ of [1, 2]) await run('support', 'arg=refund\ninput.order=ch_1\n', alice)
    expect(once[0]).toMatch(/^[0-9a-f]{64}\.2$/)
    expect(once[1]).not.toBe(once[0])
  })

  it('refuses the copy of a signed action, and pays once', async () => {
    const taken = new Set<string>()
    const kept = { ...base, ACCOUNTS: { idFromName: (id: string) => id, get: (of: string) => ({ holds: async () => true, takes: async (id: string) => !taken.has(`${of} ${id}`) && Boolean(taken.add(`${of} ${id}`)) }) } } as never
    const signed = request('POST', '/spots/support', 'arg=refund\ninput.order=ch_1\n', alice)
    const copy = signed.clone() as Request
    expect((await worker.fetch(signed, kept)).status).toBe(200)
    const again = await worker.fetch(copy, kept)
    expect([again.status, await again.json()]).toEqual([409, { error: 'This request was used already. Look at what it did, then try again.' }])
    expect(once).toHaveLength(1)
  })

  it('tells a spot who called and their roles', async () => {
    expect(await run('support', 'arg=show\n', victor)).toEqual([200, 'item=hello\ntitle=Hello victor\ndetail=viewer\nselectable=false\n\nitem=refund\ntitle=Refund an order\nicon=creditcard\naction=refund\n'])
  })

  it('lends no one an action that no role of theirs names, though Support calls it', async () => {
    expect(await run('support', 'arg=refund\ninput.order=ch_1\n', victor)).toEqual([403, JSON.stringify({ error: "You can't run stripe.find on this server." })])
    expect(asked).toEqual([])
  })

  it('hides Stripe from Alice, whose role runs it only through Support', async () => {
    for (const word of ['refund', 'find', 'show']) expect(await run('stripe', `arg=${word}\ninput.order=ch_1\ninput.amount=80\n`, alice)).toEqual([404, JSON.stringify({ error: 'This server has no spot stripe.' })])
    expect((await run('stripe', 'arg=refund\ninput.order=ch_1\ninput.amount=80\ninput.through=support\nthrough=support\n', alice))[0]).toBe(404)
    const listed = await (await worker.fetch(request('GET', '/spots', null, alice), env)).text()
    expect([...listed.matchAll(/^item=(.*)$/gm)].map(([, id]) => id)).toEqual(['support'])
    expect(asked).toEqual([])
  })

  it('answers 404 to a person with no role, and to a call with no signature', async () => {
    for (const who of [stranger, undefined]) expect((await run('support', 'arg=refund\ninput.order=ch_1\n', who))[0]).toBe(404)
    expect(asked).toEqual([])
  })

  it("gives the caller the reason of a spot's own rule", async () => {
    amount = 24_000
    expect(await run('support', 'arg=refund\ninput.order=ch_1\n', alice)).toEqual([200, 'error=A refund over $100 needs a lead.\n'])
    expect(asked).toHaveLength(1)
  })

  it('logs each action once, with who, what and how it ended, and no secret', async () => {
    const spy = vi.spyOn(console, 'log').mockImplementation(() => {})
    await run('support', 'arg=show\n', alice)
    await run('support', 'arg=refund\ninput.order=ch_1\n', alice)
    await run('support', 'arg=refund\ninput.order=ch_2\n', victor)
    const [found, ...rest] = lines(spy)
    expect(found).toEqual({ time: expect.any(String), call: expect.stringMatching(/^[0-9a-f]{64}\.1$/), spot: 'stripe', action: 'find', through: 'support', account: alice.events[0].id, name: 'alice', inputs: { order: 'ch_1' }, status: 'done', ms: expect.any(Number) })
    expect(rest.map(({ spot, action, name, status, error }) => [spot, action, name, status, error])).toEqual([
      ['stripe', 'refund', 'alice', 'done', undefined],
      ['support', 'refund', 'alice', 'done', undefined],
      ['stripe', 'find', 'victor', 'refused', "You can't run stripe.find on this server."],
      ['support', 'refund', 'victor', 'refused', "You can't run stripe.find on this server."],
    ])
    expect(JSON.stringify(spy.mock.calls)).not.toContain('Bearer')
    spy.mockRestore()
  })

  it('posts each line to the address that LOG_TO names, and writes it to stdout when that fails', async () => {
    const [out, fault] = [vi.spyOn(console, 'log').mockImplementation(() => {}), vi.spyOn(console, 'error').mockImplementation(() => {})]
    const sent: string[] = []
    let status = 200
    vi.stubGlobal('fetch', async (url: string, init: RequestInit) => {
      if (url !== 'https://log.example.com/in') return Response.json({ amount })
      sent.push(String(init.body))
      return new Response('', { status })
    })
    const refund = async () => {
      const waits: Promise<unknown>[] = []
      await worker.fetch(request('POST', '/spots/support', 'arg=refund\ninput.order=ch_1\n', alice), { ...base, LOG_TO: 'https://log.example.com/in' } as never, { waitUntil: (work) => waits.push(work) })
      await Promise.all(waits)
    }
    await refund()
    expect([sent.length, out.mock.calls.length]).toEqual([3, 0])
    status = 500
    await refund()
    expect(out.mock.calls).toEqual(sent.slice(3).map((line) => [line]))
    expect(fault).toHaveBeenCalledWith("The log's address took no line: it answered 500.")
    out.mockRestore()
    fault.mockRestore()
  })

  it('checks a signature against its public address behind a proxy, and names that one in spot.toml', async () => {
    const url = 'https://shop.example.ts.net/spots/support/spot.toml'
    const proxied = new Request('http://localhost:8792/spots/support/spot.toml', { headers: { authorization: authorization(alice.key, url, 'GET', null, undefined, alice.events) } })
    const answer = await worker.fetch(proxied, { ...base, SERVER_URL: 'https://shop.example.ts.net/' } as never)
    expect([answer.status, (await answer.text()).includes('"shop.example.ts.net" = {')]).toEqual([200, true])
  })

  it('serves a spot.toml with no bindings', async () => {
    const toml = await (await worker.fetch(request('GET', '/spots/support/spot.toml', null, alice), env)).text()
    expect(toml).toContain('title = "Support"')
    expect(toml).not.toMatch(/bindings|payments/)
  })
})
