import { keyHash, type NostrEvent, previousId, tagValue, verifiedEvent } from './event.ts'
import { Refusal } from '../refusal.ts'
import { ACCOUNT } from './kinds.ts'

/** The form of a handle, the name of an account. */
export const HANDLE = /^[a-z0-9_-]{3,20}$/

/** A verified chain of account events, oldest first. */
export class Account {
  readonly events: NostrEvent[]

  private constructor(events: NostrEvent[]) {
    this.events = events
  }

  /** Checks every signature and link of the chain, or throws a `Refusal`. */
  static verified(value: unknown): Account {
    if (!Array.isArray(value) || value.length === 0) throw new Refusal('The account holds no events.')
    const events = value.map(verifiedEvent)
    events.forEach((event, index) => {
      if (event.kind !== ACCOUNT) throw new Refusal(`Event ${event.id} is not an account event.`)
      if (!tagValue(event, 'next')) throw new Refusal(`Event ${event.id} names no next key.`)
      if (index === 0) {
        if (tagValue(event, 'o') !== undefined || previousId(event) !== undefined) {
          throw new Refusal(`The first event ${event.id} names an account or a previous event.`)
        }
        return
      }
      const before = events[index - 1]
      if (tagValue(event, 'o') !== events[0].id) throw new Refusal(`Event ${event.id} names another account.`)
      if (previousId(event) !== before.id) throw new Refusal(`Event ${event.id} does not follow ${before.id}.`)
      if (keyHash(event.pubkey) !== tagValue(before, 'next')) {
        throw new Refusal(`Event ${event.id} is signed by a key that ${before.id} did not name.`)
      }
    })
    return new Account(events)
  }

  get id(): string {
    return this.events[0].id
  }

  /** The key the account holds now: its last event's. */
  get key(): string {
    return this.events[this.events.length - 1].pubkey
  }

  /** Every key the account has held, oldest first. */
  get keys(): string[] {
    return this.events.map((event) => event.pubkey)
  }

  /** The last place in the chain of `pubkey`, or -1 when the account never held it. */
  place(pubkey: string): number {
    return this.keys.lastIndexOf(pubkey)
  }

  /** Whether an event after `place` vouches for the release `id` with a `["vouch", id]` tag. */
  vouches(id: string, place: number): boolean {
    return this.events.slice(place + 1).some((event) => event.tags.some((tag) => tag[0] === 'vouch' && tag[1] === id))
  }
}
