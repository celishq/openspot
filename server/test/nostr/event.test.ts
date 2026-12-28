import { describe, expect, it } from 'vitest'
import { isAuthentic } from '../../src/nostr/event.ts'
import { Key } from '../../src/nostr/key.ts'

describe('an event', () => {
  it('is authentic when signed, and not once a tag changes', () => {
    const event = Key.random().sign({ kind: 1985, created_at: 0, tags: [['e', 'a'.repeat(64)]], content: '' })
    expect(isAuthentic(event)).toBe(true)
    expect(isAuthentic({ ...event, tags: [['e', 'b'.repeat(64)]] })).toBe(false)
  })
})
