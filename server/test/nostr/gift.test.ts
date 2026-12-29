import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { isAuthentic, type NostrEvent, tagValue } from '../../src/nostr/event.ts'
import { opened, wrapped } from '../../src/nostr/gift.ts'
import { Key } from '../../src/nostr/key.ts'

const [door, channel, other] = [Key.random(), Key.random(), Key.random()]
const now = 1_800_000_000

describe('a gift', () => {
  it('gives its reader the text, its tags, its time and who sealed it', () => {
    const gift = wrapped({ content: 'Your code is 482913', tags: [['subject', 'Sign in']] }, door, channel.pubkey, { now })
    expect(opened(gift, channel)).toMatchObject({ pubkey: door.pubkey, content: 'Your code is 482913', tags: [['p', channel.pubkey], ['subject', 'Sign in']], created_at: now })
  })

  it('shows only its reader and when it expires', () => {
    const gift = wrapped({ content: 'Your code is 482913', tags: [] }, door, channel.pubkey, { now, expiration: now + 600 })
    expect(isAuthentic(gift)).toBe(true)
    expect(gift.pubkey).not.toBe(door.pubkey)
    expect(gift.tags).toEqual([['p', channel.pubkey], ['expiration', String(now + 600)]])
    expect(gift.created_at).toBeLessThanOrEqual(now)
    expect(JSON.stringify(gift)).not.toContain('482913')
    expect(tagValue(gift, 'subject')).toBeUndefined()
  })

  it('opens for no other key, and not once it was changed', () => {
    const gift = wrapped({ content: 'Hello', tags: [] }, door, channel.pubkey, { now })
    expect(() => opened(gift, other)).toThrow()
    expect(() => opened({ ...gift, tags: [] }, channel)).toThrow()
  })

  it('opens on a door when the Mac made it, and the other way round', () => {
    const lines = readFileSync(new URL('fixture/gifts.jsonl', import.meta.url), 'utf8').trim().split('\n')
    expect(lines).toHaveLength(4)
    for (const line of lines) {
      const { to, from, content, gift } = JSON.parse(line) as { to: string; from: string; content: string; gift: NostrEvent }
      expect(opened(gift, Key.fromHex(to))).toMatchObject({ pubkey: from, content, created_at: now })
    }
  })

  it('refuses a text that names another sender than its seal', () => {
    const inner = JSON.stringify({ ...door.sign({ kind: 14, created_at: now, tags: [], content: 'Hello' }), sig: undefined })
    const seal = other.sign({ kind: 13, created_at: now, tags: [], content: other.conversation(channel.pubkey).lock(inner) })
    const outer = Key.random()
    const gift = outer.sign({ kind: 1059, created_at: now, tags: [['p', channel.pubkey]], content: outer.conversation(channel.pubkey).lock(JSON.stringify(seal)) })
    expect(() => opened(gift, channel)).toThrow('another sender')
  })
})
