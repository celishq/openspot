import { type Block } from '../frame/blocks.ts'
import type { Call } from '../spots/call.ts'
import type { Spot, SpotFacts } from '../spots/spot.ts'
import { type Action, SpotToml } from '../spots/spot-toml.ts'
import type { Entity } from './entity.ts'
import { routeTo } from './entity-route.ts'
import { block, Loan } from './loan.ts'

/** How many actions stand as buttons on a page; the rest are in its menu. */
const BUTTONS = 3

const tomls = new WeakMap<SpotFacts, SpotToml>()

/** What `spot.toml` of a spot says, read once. */
export function tomlOf({ facts }: Spot): SpotToml {
  const read = tomls.get(facts) ?? new SpotToml(facts.toml)
  tomls.set(facts, read)
  return read
}

/** An action that a spot offers for an entity. */
export type Offer = { spot: Spot; name: string; action: Action }

/** What the spots of a server have for its entities, as far as the caller of `call` may use it. */
export class Offers {
  private readonly call: Call

  constructor(call: Call) {
    this.call = call
  }

  /** The spot that lists every `entity`. */
  listing({ facts: { list } }: Entity): Spot | undefined {
    const { server: { spots, access }, caller } = this.call
    return list !== undefined && access.allows(caller, list, { action: 'show' }) ? spots[list] : undefined
  }

  /** The actions that take `entity` and offer `what`, by the title of their spot, those that destroy something last. */
  of({ name }: Entity, what: 'facts' | 'actions'): Offer[] {
    const { server: { spots, access }, caller } = this.call
    return Object.values(spots).flatMap((spot) => Object.entries(tomlOf(spot).actions)
      .filter(([action, { takes, offers }]) => takes?.includes(name) && offers?.includes(what) && access.allows(caller, spot.id, { action }))
      .map(([action, declared]) => ({ spot, name: action, action: declared })))
      .sort((a, b) => Number(a.action.destructive) - Number(b.action.destructive) || a.spot.facts.title.localeCompare(b.spot.facts.title))
  }

  /** Every spot that has something for `entity`. */
  spots(entity: Entity): Spot[] {
    const list = this.listing(entity)
    return [...new Set([...(list ? [list] : []), ...this.of(entity, 'facts').map(({ spot }) => spot), ...this.of(entity, 'actions').map(({ spot }) => spot)])]
  }

  /** The buttons of what every spot does with `entity`, in the menu of a row or of a page, whose first ones also stand at its foot. */
  buttons(entity: Entity, scope: 'item' | 'spot'): Block[] {
    return this.of(entity, 'actions').map(({ spot, name, action: { title = name, icon, confirm, destructive } }, at) => block('button', this.loan(spot).named(name), {
      title, icon, confirm, scope, pin: scope === 'spot' && at < BUTTONS ? 'bottom' : undefined, close: 'false', destructive: destructive ? 'true' : undefined,
    }))
  }

  /** The blocks of `spot` on the sheets of the one with `key`. */
  loan(spot: Spot, key = ''): Loan {
    return new Loan(spot.id, (route) => routeTo(key, spot.id, route), tomlOf(spot))
  }
}
