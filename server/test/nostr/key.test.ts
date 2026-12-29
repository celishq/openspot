import { describe, expect, it } from 'vitest'
import { hexKey, Key } from '../../src/nostr/key.ts'

const KEY = Key.fromHex('04'.repeat(32)).pubkey
const NPUB = 'npub1gcnhnt2245u4z3s5w5d8zzzl9ugwr3a9j0jwqv80kku8y889tv9sg89jj8'

describe('a public key', () => {
  it('reads an npub as its hex key, and keeps a hex key as it is', () => {
    expect(hexKey(NPUB)).toBe(KEY)
    expect(hexKey(KEY)).toBe(KEY)
  })

  it('reads no key from an npub with a typo', () => {
    const typo = NPUB.replace('gcnh', 'gcnq')
    expect(hexKey(typo)).toBe(typo)
    expect(hexKey(NPUB.slice(0, -1))).toBe(NPUB.slice(0, -1))
  })
})
