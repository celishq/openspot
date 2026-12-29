import { env } from 'cloudflare:test'
import { expect, it } from 'vitest'
import { HTTP_AUTH_SKEW } from '../../src/nostr/http.ts'

it('holds the newest keys of an account, and refuses a key it replaced or a rival replacement', async () => {
  const known = env.ACCOUNTS.get(env.ACCOUNTS.idFromName('account'))
  expect(await known.holds(['a'])).toBe(true)
  expect(await known.holds(['a', 'b'])).toBe(true)
  expect(await known.holds(['a', 'b'])).toBe(true)
  expect(await known.holds(['a'])).toBe(false)
  expect(await known.holds(['a', 'c'])).toBe(false)
  expect(await env.ACCOUNTS.get(env.ACCOUNTS.idFromName('other')).holds(['a'])).toBe(true)
})

it('takes each call once for as long as its signature can hold, then forgets it', async () => {
  const known = env.ACCOUNTS.get(env.ACCOUNTS.idFromName('member/ana'))
  const now = Date.now()
  const holds = now + 2 * HTTP_AUTH_SKEW * 1000
  expect(await known.takes('a', now)).toBe(true)
  expect(await known.takes('b', now)).toBe(true)
  for (const at of [now, holds]) expect(await known.takes('a', at)).toBe(false)
  expect(await env.ACCOUNTS.get(env.ACCOUNTS.idFromName('member/bo')).takes('a', now)).toBe(true)
  expect(await known.takes('a', holds + 600_000)).toBe(true)
})
