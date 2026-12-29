import { DurableObject } from 'cloudflare:workers'
import type { Env } from '../env.ts'
import { HTTP_AUTH_SKEW } from '../nostr/http.ts'

/** How long a call is remembered, in milliseconds: the two minutes that its signature can hold, and one for clocks that differ. */
const REMEMBERED = 3 * HTTP_AUTH_SKEW * 1000

/** What the server remembers of who signs: the newest keys of an account, so a key it replaced is refused, or the last calls of a member, so a copy is. */
export class KnownAccount extends DurableObject<Env> {
  /** Whether the last of `keys`, all the account has held, oldest first, is its newest; keeps them when they add to what it knows. */
  async holds(keys: string[]): Promise<boolean> {
    const known = this.ctx.storage.kv.get<string[]>('keys') ?? []
    if (!known.every((key, place) => keys[place] === key)) return false
    if (keys.length > known.length) this.ctx.storage.kv.put('keys', keys)
    return true
  }

  /** Whether the call `id` comes for the first time, and remembers it for as long as its signature can hold. */
  async takes(id: string, now = Date.now()): Promise<boolean> {
    const calls = Object.entries(this.ctx.storage.kv.get<Record<string, number>>('calls') ?? {}).filter(([, until]) => until >= now)
    if (calls.some(([taken]) => taken === id)) return false
    this.ctx.storage.kv.put('calls', Object.fromEntries([...calls, [id, now + REMEMBERED]]))
    return true
  }
}
