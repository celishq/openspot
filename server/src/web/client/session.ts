import { hkdf } from '@noble/hashes/hkdf.js'
import { sha256 } from '@noble/hashes/sha2.js'
import { Key } from '../../nostr/key.ts'

const text = (words: string) => new TextEncoder().encode(words)

/** What a passkey is asked for, the same each time, so it gives the same secret. */
export const SALT = text('openspot-server passkey v1')

/** The signing key that the secret of a passkey makes. */
export const keyOf = (secret: Uint8Array) => new Key(hkdf(sha256, secret, text('openspot-server'), text('signing key v1'), 32))

/** How long a passkey counts as just used, in milliseconds. */
export const FRESH = 5 * 60_000

/** What gives the secret of a person's passkey: a new one made for `name`, or one they have, the one of `id` when it's given. */
export interface Passkeys {
  make: (name: string) => Promise<{ id: string; secret: Uint8Array }>
  ask: (id?: string) => Promise<{ id: string; secret: Uint8Array }>
}

/** A person signed in with a passkey. The key it makes stays in memory, and leaves with the page. */
export class Session {
  readonly key: Key
  private readonly id: string
  private readonly passkeys: Passkeys
  private readonly now: () => number
  private used: number

  private constructor(passkeys: Passkeys, { id, secret }: { id: string; secret: Uint8Array }, now: () => number) {
    this.passkeys = passkeys
    this.id = id
    this.key = keyOf(secret)
    this.now = now
    this.used = now()
  }

  /** Signs in: with a new passkey for `name` when it's given, or else with one the person has. */
  static async open(passkeys: Passkeys, name?: string, now = Date.now): Promise<Session> {
    return new Session(passkeys, name === undefined ? await passkeys.ask() : await passkeys.make(name), now)
  }

  /** Asks for the passkey again when it was last used more than `FRESH` ago, as each change does. */
  async confirm(): Promise<void> {
    if (this.now() - this.used <= FRESH) return
    await this.passkeys.ask(this.id)
    this.used = this.now()
  }
}
