import type { Signer } from '../../nostr/http.ts'
import { ANYONE, type Config } from '../config.ts'
import { Grant } from './grant.ts'

/** Who makes a call: the id of their account when they signed with one, their name in `[members]` when they have one, and their roles. */
export type Caller = { account?: string; name?: string; roles: string[] }

/** Who may run what, as `config` says: nothing is open unless a role of the caller names it. */
export class Access {
  private readonly config: Config
  private readonly can: Record<string, Grant[]>

  constructor(config: Config) {
    this.config = config
    this.can = Object.fromEntries(Object.entries(config.roles).map(([role, { can }]) => [role, can.map((text) => new Grant(text))]))
  }

  /** The caller that `signer` is, or that a call with no signature has. */
  caller(signer?: Signer): Caller {
    const name = signer && Object.entries(this.config.members).find(([, id]) => id === signer.account?.id || id === signer.key)?.[0]
    const held = Object.entries(this.config.roles).filter(([role, { members }]) => role === ANYONE || (name !== undefined && members.includes(name)))
    return { account: signer?.account?.id, name, roles: held.map(([role]) => role) }
  }

  /** Whether `caller` sees `spot` in the list and gets its `spot.toml`: they may run it, or one action of it. */
  sees(caller: Caller, spot: string): boolean {
    return this.grants(caller).some((grant) => grant.opens(spot))
  }

  /** Whether `caller` may run `word` of `spot`. */
  allows(caller: Caller, spot: string, word: string): boolean {
    return this.grants(caller).some((grant) => grant.allows(spot, word))
  }

  /** Whether anyone sees `spot`, so a call needs no signature. */
  isOpen(spot: string): boolean {
    return this.sees(this.caller(), spot)
  }

  private grants({ roles }: Caller): Grant[] {
    return roles.flatMap((role) => this.can[role])
  }
}
