import type { Signer } from '../nostr/http.ts'
import { ANYONE, type Config } from '../config.ts'
import { AUTOMATIC, EVERY_SPOT, SPOT_MEMBER } from '../automatic/words.ts'
import { Grant } from './grant.ts'
import type { Reach } from './reach.ts'

/** Who makes a call: the id of their account when they signed with one, their name in `[members]` when they have one, and their roles. A spot that runs by itself is one too, by its id and a name such as `spot:stripe`. */
export type Caller = { account?: string; name?: string; spot?: string; roles: string[] }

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

  /** The spot `id` as the caller of what it does by itself. */
  spot(id: string): Caller {
    const name = `${SPOT_MEMBER}${id}`
    return { name, spot: id, roles: this.rolesOf(name) }
  }

  /** The member or the spot `name` with the roles they hold, when there is one. */
  member(name: string): Caller | undefined {
    if (name.startsWith(SPOT_MEMBER)) return this.spot(name.slice(SPOT_MEMBER.length))
    return Object.hasOwn(this.config.members, name) ? { name, roles: this.rolesOf(name) } : undefined
  }

  private rolesOf(name?: string): string[] {
    return Object.entries(this.config.roles).filter(([role, { members }]) => role === ANYONE || (name !== undefined && (members.includes(name) || (name.startsWith(SPOT_MEMBER) && members.includes(EVERY_SPOT))))).map(([role]) => role)
  }

  /** Whether `caller` sees `spot` in the list and gets its `spot.toml`: they may run it, or one action of it. */
  sees(caller: Caller, spot: string): boolean {
    return this.grants(caller).some((grant) => grant.opens(spot))
  }

  /** Whether `caller` may run the action or the word of `spot` that they reached: a spot runs everything of its own, and nobody calls a word that it hears by itself. */
  allows(caller: Caller, spot: string, { action, through }: Omit<Reach, 'call'>): boolean {
    if (caller.spot === spot) return true
    if (AUTOMATIC.includes(action)) return false
    return this.grants(caller).some((grant) => grant.allows(spot, action, through))
  }

  /** Whether `caller` may approve what waits for `action` of `spot`: a role names that action itself, since the spot alone doesn't give it. */
  approves(caller: Caller, spot: string, action: string): boolean {
    return this.grants(caller).some((grant) => grant.names(spot, action))
  }

  /** Whether `caller` may see the automatic runs of `word` of `spot`: a role of a member names that word itself. */
  watches(caller: Caller, spot: string, word: string): boolean {
    return caller.name !== undefined && caller.spot === undefined && this.approves(caller, spot, word)
  }

  /** Whether anyone sees `spot`, so a call needs no signature. */
  isOpen(spot: string): boolean {
    return this.sees(this.caller(), spot)
  }

  private grants({ roles }: Caller): Grant[] {
    return roles.flatMap((role) => this.can[role])
  }
}
