import { env } from 'cloudflare:test'
import { expect, it } from 'vitest'

it('holds the newest keys of an account, and refuses a key it replaced or a rival replacement', async () => {
  const known = env.ACCOUNTS.get(env.ACCOUNTS.idFromName('account'))
  expect(await known.holds(['a'])).toBe(true)
  expect(await known.holds(['a', 'b'])).toBe(true)
  expect(await known.holds(['a', 'b'])).toBe(true)
  expect(await known.holds(['a'])).toBe(false)
  expect(await known.holds(['a', 'c'])).toBe(false)
  expect(await env.ACCOUNTS.get(env.ACCOUNTS.idFromName('other')).holds(['a'])).toBe(true)
})
