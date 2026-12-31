import { authorization } from '../../src/nostr/http.ts'
import { Key } from '../../src/nostr/key.ts'
import { describe, expect, it } from 'vitest'
import { Access } from '../../src/access/access.ts'
import type { Env } from '../../src/env.ts'
import { server } from '../../src/server.ts'
import { type Person, person, rekeyed, request } from '../../src/testing/person.ts'

const ORIGIN = 'http://localhost:8792'
const TOML = 'main = "echo.js"\ntitle = "Echo"\n'
const [alice, maria, stranger] = [person(), person(), person()]
const bot = Key.random()
const mac = person()
const spot = { handlers: { show: () => 'item=a\n', find: () => 'item=b\n', refund: () => 'item=c\n' }, inputs: { find: {}, refund: {} }, settings: {}, bindings: {}, toml: TOML }
const worker = server({ config: {
    members: { alice: alice.events[0].id, maria: maria.events[0].id, bot: [mac.events[0].id, bot.pubkey] },
    roles: {
      support: { members: ['alice'], can: ['support', 'stripe.find'] },
      lead: { members: ['maria', 'bot'], can: ['support', 'stripe.*'] },
      anyone: { members: [], can: ['open.find'] },
    },
    settings: {},
  }, served: { support: { ...spot, title: 'Support' }, stripe: { ...spot, title: 'Stripe' }, open: { ...spot, title: 'Open' } } })

/** The Worker's env, whose `ACCOUNTS` keeps the newest keys of each account in memory. */
function environment(): Env {
  const known = new Map<string, string[]>()
  return {
    ACCOUNTS: {
      idFromName: (id: string) => id,
      get: (id: string) => ({
        holds: async (keys: string[]) => {
          const held = known.get(id) ?? []
          if (held.some((key, place) => keys[place] !== key)) return false
          known.set(id, keys)
          return true
        },
        takes: async () => true,
      }),
    },
  } as never
}

async function answer(method: string, path: string, body: string | null, who?: Key | Person, env = environment()): Promise<[number, string]> {
  const response = await worker.fetch(request(method, path, body, who), env)
  return [response.status, await response.text()]
}

const run = (spotId: string, word: string, who?: Key | Person, env?: Env) => answer('POST', `/spots/${spotId}`, `arg=${word}\n`, who, env)
const refusal = (status: number, error: string) => [status, JSON.stringify({ error })]

describe('the list of spots', () => {
  it('names to each caller the spots that a role of theirs opens, or opens an action of', async () => {
    const items = async (who?: Key | Person) => [...(await answer('GET', '/spots', null, who))[1].matchAll(/^item=(.*)$/gm)].map(([, id]) => id)
    expect(await items(alice)).toEqual(['support', 'stripe', 'open'])
    for (const who of [undefined, stranger, Key.random()]) expect(await items(who)).toEqual(['open'])
  })
})

describe('a call', () => {
  it('runs each word of a spot that a role names whole, and only the action that a role names by itself', async () => {
    expect(await run('support', 'show', alice)).toEqual([200, 'item=a\n'])
    expect(await run('stripe', 'find', alice)).toEqual([200, 'item=b\n'])
    expect(await run('stripe', 'refund', alice)).toEqual(refusal(403, "You can't run stripe.refund on this server."))
    expect(await run('stripe', 'show', alice)).toEqual(refusal(403, "You can't run stripe.show on this server."))
    for (const who of [maria, bot]) expect(await run('stripe', 'refund', who)).toEqual([200, 'item=c\n'])
  })

  it('takes each key of a member who has several as the same person', async () => {
    for (const who of [mac, bot]) expect(await run('stripe', 'refund', who)).toEqual([200, 'item=c\n'])
  })

  it('finds no spot when no role of the caller names it, as when there is none', async () => {
    for (const who of [undefined, stranger]) {
      expect(await run('stripe', 'find', who)).toEqual(refusal(404, 'This server has no spot stripe.'))
      expect(await answer('GET', '/spots/stripe/spot.toml', null, who)).toEqual(refusal(404, 'This server has no spot stripe.'))
    }
    expect(await run('nope', 'find', maria)).toEqual(refusal(404, 'This server has no spot nope.'))
  })

  it('answers nothing for a word that the spot has no function for', async () => {
    expect(await run('open', 'press')).toEqual([200, ''])
  })
})

describe('a spot that runs by itself', () => {
  const access = new Access({ members: {}, roles: { night: { members: ['spot:report'], can: ['shelf.put'] }, each: { members: ['spot:*'], can: ['open'] } }, settings: {} })

  it('runs everything of its own, and of another spot only what a role names for it or for every spot', () => {
    const [report, hooks] = [access.spot('report'), access.member('spot:hooks')]
    expect(report).toEqual({ name: 'spot:report', spot: 'report', roles: ['night', 'each'] })
    expect(hooks?.roles).toEqual(['each'])
    expect(['schedule', 'clear'].map((action) => access.allows(report, 'report', { action }))).toEqual([true, true])
    expect(['put', 'clear'].map((action) => access.allows(report, 'shelf', { action }))).toEqual([true, false])
    expect(hooks && [access.allows(hooks, 'shelf', { action: 'put' }), access.allows(hooks, 'open', { action: 'show' })]).toEqual([false, true])
  })
})

describe('a signature', () => {
  const forged = (path: string, signed: { url?: string; method?: string; body?: string }) => {
    const header = authorization(alice.key, signed.url ?? `${ORIGIN}${path}`, signed.method ?? 'POST', signed.body ?? 'arg=find\n', undefined, alice.events)
    return worker.fetch(new Request(`${ORIGIN}${path}`, { method: 'POST', body: 'arg=find\n', headers: { authorization: header } }), environment())
  }

  it('is refused with 401 when it is for another URL, method or body', async () => {
    const faults: [Parameters<typeof forged>[1], string][] = [
      [{ url: `${ORIGIN}/spots/open` }, `The event signs ${ORIGIN}/spots/open, which is not the URL of this request.`],
      [{ method: 'GET' }, 'The event signs GET, not POST.'],
      [{ body: 'arg=refund\n' }, 'The event signs another body.'],
    ]
    for (const [signed, error] of faults) {
      const response = await forged('/spots/stripe', signed)
      expect([response.status, await response.json()]).toEqual([401, { error }])
    }
  })

  it('that does not hold still runs what is open to anyone', async () => {
    expect((await forged('/spots/open', { body: 'other' })).status).toBe(200)
  })

  it('by a key that the account replaced is refused once the new key was seen, and the new key keeps the roles', async () => {
    const env = environment()
    const now = rekeyed(alice)
    expect((await run('stripe', 'find', alice, env))[0]).toBe(200)
    expect((await run('stripe', 'find', now, env))[0]).toBe(200)
    expect(await run('stripe', 'find', alice, env)).toEqual([403, JSON.stringify({ error: 'The account replaced this key.', reason: 'replaced' })])
  })
})

describe('the spot.toml', () => {
  it('of a spot that is not open authorizes to the host the request came to, and of an open one is as it is', async () => {
    expect(await answer('GET', '/spots/support/spot.toml', null, alice)).toEqual([200, `${TOML}\n[uses.network]\n"localhost:8792" = { why = "Runs this spot as you.", authorize = true }\n`])
    expect(await answer('GET', '/spots/open/spot.toml', null)).toEqual([200, TOML])
  })
})
