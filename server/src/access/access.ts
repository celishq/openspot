import type { Signer } from '../nostr/http.ts'
import { ANYONE, type Config } from '../config.ts'
import { Grant } from './grant.ts'
import type { Reach } from './reach.ts'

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
    const name = signer && Object.entries(this.config.members).find(([, ids]) => [ids].flat().some((id) => id === signer.account?.id || id === signer.key))?.[0]
    return { account: signer?.account?.id, name, roles: this.rolesOf(name) }
  }

  /** The member `name` with the roles they hold, when there is one. */
  member(name: string): Caller | undefined {
    return Object.hasOwn(this.config.members, name) ? { name, roles: this.rolesOf(name) } : undefined
  }

  private rolesOf(name?: string): string[] {
    return Object.entries(this.config.roles).filter(([role, { members }]) => role === ANYONE || (name !== undefined && members.includes(name))).map(([role]) => role)
  }

  /** Whether `caller` sees `spot` in the list and gets its `spot.toml`: they may run it, or one action of it. */
  sees(caller: Caller, spot: string): boolean {
    return this.grants(caller).some((grant) => grant.opens(spot))
  }

  /** Whether `caller` may run the action or the word of `spot` that they reached. */
  allows(caller: Caller, spot: string, { action, through }: Omit<Reach, 'call'>): boolean {
    return this.grants(caller).some((grant) => grant.allows(spot, action, through))
  }

  /** Whether `caller` may approve what waits for `action` of `spot`: a role names that action itself, since the spot alone doesn't give it. */
  approves(caller: Caller, spot: string, action: string): boolean {
    return this.grants(caller).some((grant) => grant.names(spot, action))
  }

  /** Whether anyone sees `spot`, so a call needs no signature. */
  isOpen(spot: string): boolean {
    return this.sees(this.caller(), spot)
  }

  private grants({ roles }: Caller): Grant[] {
    return roles.flatMap((role) => this.can[role])
  }
}
