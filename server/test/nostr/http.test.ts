import { describe, expect, it } from 'vitest'
import { keyHash, type NostrEvent, sha256Hex } from '../../src/nostr/event.ts'
import { Refusal } from '../../src/nostr/refusal.ts'
import { authorization, verifiedSigner } from '../../src/nostr/http.ts'
import { Key } from '../../src/nostr/key.ts'

const url = 'https://openspot.sh/analytics/sql'
const now = 1_765_620_000
const key = Key.random()

function signed(request: { url?: string; method?: string; body?: string; at?: number; kind?: number }) {
  const body = request.body ?? 'SELECT 1'
  const tags = [
    ['u', request.url ?? url],
    ['method', request.method ?? 'POST'],
    ['payload', sha256Hex(new TextEncoder().encode(body))],
  ]
  const event = key.sign({ kind: request.kind ?? 27235, created_at: request.at ?? now, tags, content: '' })
  return `Nostr ${btoa(JSON.stringify(event))}`
}

function post(authorization: string | null, body = 'SELECT 1', at = url) {
  const headers = authorization ? { authorization } : undefined
  return new Request(at, { method: 'POST', headers, body })
}

describe('a signed request', () => {
  it('names the key that signed its URL, method and body', async () => {
    expect((await verifiedSigner(post(signed({})), { now })).key).toBe(key.pubkey)
  })

  it('refuses no header, or a header of another scheme or shape, and says why', async () => {
    await expect(verifiedSigner(post(null), { now })).rejects.toThrow('The request has no Authorization: Nostr header.')
    await expect(verifiedSigner(post('Bearer abc'), { now })).rejects.toThrow('The request has no Authorization: Nostr header.')
    await expect(verifiedSigner(post('Nostr not-base64!'), { now })).rejects.toThrow('The Authorization header is not base64 of an event.')
  })

  it('refuses another URL, method, body, time or kind, and says which', async () => {
    await expect(verifiedSigner(post(signed({ url: 'https://openspot.sh/other' })), { now })).rejects.toThrow('The event signs https://openspot.sh/other, which is not the URL of this request.')
    await expect(verifiedSigner(post(signed({ method: 'GET' })), { now })).rejects.toThrow('The event signs GET, not POST.')
    await expect(verifiedSigner(post(signed({}), 'SELECT 2'), { now })).rejects.toThrow('The event signs another body.')
    await expect(verifiedSigner(post(signed({ at: now - 61 })), { now })).rejects.toThrow("The event is more than 60 seconds from the server's time.")
    await expect(verifiedSigner(post(signed({ kind: 1 })), { now })).rejects.toThrow('The Authorization header holds no event of kind 27235.')
  })

  it('refuses a signature that is not the key’s', async () => {
    const event = JSON.parse(atob(signed({}).slice(6)))
    const forged = `Nostr ${btoa(JSON.stringify({ ...event, pubkey: Key.random().pubkey }))}`
    await expect(verifiedSigner(post(forged), { now })).rejects.toThrow(Refusal)
  })

  it('takes the public origin of a server behind a proxy in place of the one it sees', async () => {
    const behind = post(signed({}), 'SELECT 1', 'http://127.0.0.1:8787/analytics/sql')
    await expect(verifiedSigner(behind, { now })).rejects.toThrow(Refusal)
    expect((await verifiedSigner(behind, { now, origin: 'https://openspot.sh' })).key).toBe(key.pubkey)
  })

  it('needs no payload tag for a request with no body', async () => {
    const event = key.sign({ kind: 27235, created_at: now, tags: [['u', url], ['method', 'GET']], content: '' })
    const request = new Request(url, { headers: { authorization: `Nostr ${btoa(JSON.stringify(event))}` } })
    expect((await verifiedSigner(request, { now })).key).toBe(key.pubkey)
  })
})

describe('the header a key signs', () => {
  it('holds for its URL, method and body, and for no other body', async () => {
    const header = authorization(key, url, 'POST', 'SELECT 1', now)
    expect((await verifiedSigner(post(header), { now })).key).toBe(key.pubkey)
    await expect(verifiedSigner(post(header, 'SELECT 2'), { now })).rejects.toThrow('The event signs another body.')
  })

  it('signs a request with no body, which holds with no payload', async () => {
    const header = authorization(key, url, 'GET', null, now)
    expect((await verifiedSigner(new Request(url, { headers: { authorization: header } }), { now })).key).toBe(key.pubkey)
  })
})

describe('the account of a signed request', () => {
  const [first, second, third] = [Key.random(), Key.random(), Key.random()]
  const start = first.sign({ kind: 3060, created_at: 0, tags: [['next', keyHash(second.pubkey)]], content: '' })
  const replaced = second.sign({ kind: 3060, created_at: 0, tags: [['o', start.id], ['e', start.id, '', 'prev'], ['next', keyHash(third.pubkey)]], content: '' })
  const get = (by: Key, account: NostrEvent[]) => new Request(url, { headers: { authorization: authorization(by, url, 'GET', null, now, account) } })

  it('is the one whose current key signed, with the same id after a key is replaced', async () => {
    expect((await verifiedSigner(get(first, [start]), { now })).account?.id).toBe(start.id)
    const { account } = await verifiedSigner(get(second, [start, replaced]), { now })
    expect([account?.id, account?.keys]).toEqual([start.id, [first.pubkey, second.pubkey]])
  })

  it('is none when the signature carries none, and refuses one that another key signs, and one that does not follow', async () => {
    expect((await verifiedSigner(get(first, []), { now })).account).toBeUndefined()
    await expect(verifiedSigner(get(first, [start, replaced]), { now })).rejects.toThrow("The request is not signed by the account's current key.")
    await expect(verifiedSigner(get(third, [start]), { now })).rejects.toThrow("The request is not signed by the account's current key.")
    await expect(verifiedSigner(get(second, [replaced]), { now })).rejects.toThrow(Refusal)
  })
})
