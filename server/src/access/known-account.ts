import { DurableObject } from 'cloudflare:workers'
import type { Env } from '../env.ts'

/** The newest keys that a member's account signed with, so a key it replaced is refused. */
export class KnownAccount extends DurableObject<Env> {
  /** Whether the last of `keys`, all the account has held, oldest first, is its newest; keeps them when they add to what it knows. */
  async holds(keys: string[]): Promise<boolean> {
    const known = this.ctx.storage.kv.get<string[]>('keys') ?? []
    if (!known.every((key, place) => keys[place] === key)) return false
    if (keys.length > known.length) this.ctx.storage.kv.put('keys', keys)
    return true
  }
}
