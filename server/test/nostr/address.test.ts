import { describe, expect, it } from 'vitest'
import { addressOf, hexOf } from '../../src/nostr/address.ts'
import { Key } from '../../src/nostr/key.ts'

describe('an address', () => {
  it('writes a key in 52 lowercase characters and reads back to it', () => {
    for (const hex of ['00'.repeat(32), 'ff'.repeat(32), ...Array.from({ length: 50 }, () => Key.random().pubkey)]) {
      expect(addressOf(hex)).toMatch(/^[a-z0-9]{52}$/)
      expect(hexOf(addressOf(hex))).toBe(hex)
    }
  })

  it('is one form for each key, and nothing else is an address', () => {
    expect(addressOf('00'.repeat(32))).toBe('y'.repeat(52))
    for (const text of ['', 'y'.repeat(51), 'y'.repeat(53), `${'y'.repeat(51)}b`, 'Y'.repeat(52), 'l'.repeat(52)]) expect(hexOf(text)).toBeUndefined()
  })
})
