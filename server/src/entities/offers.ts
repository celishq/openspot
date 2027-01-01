import { block, Loan } from '../borrowed/loan.ts'
import type { Block } from '../frame/blocks.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import type { Action } from '../spots/spot-toml.ts'
import type { Entity } from './entity.ts'

/** How many actions stand as buttons on a sheet; the rest are in its menu. */
const BUTTONS = 3

/** An action that a spot offers for an entity. */
export type Offer = { spot: Spot; name: string; action: Action }

/** What the spots of a server have for its entities, as far as the caller of `call` may use it. */
export class Offers {
  private readonly call: Call

  constructor(call: Call) {
    this.call = call
  }

  /** The spot that shows one `entity`. */
  opening({ facts: { open } }: Entity): Spot | undefined {
    const { server: { spots, access }, caller } = this.call
    return open !== undefined && access.allows(caller, open, { action: 'show' }) ? spots[open] : undefined
  }

  /** The actions that take `entity` and offer `what`, by the title of their spot, those that destroy something last. */
  of({ name }: Entity, what: 'facts' | 'actions'): Offer[] {
    const { server: { spots, access }, caller } = this.call
    return Object.values(spots).flatMap((spot) => Object.entries(spot.toml.actions)
      .filter(([action, { takes, offers }]) => takes?.includes(name) && offers?.includes(what) && access.allows(caller, spot.id, { action }))
      .map(([action, declared]) => ({ spot, name: action, action: declared })))
      .sort((a, b) => Number(a.action.destructive) - Number(b.action.destructive) || a.spot.facts.title.localeCompare(b.spot.facts.title))
  }

  /** The buttons of what every spot does with `entity`: in the menu of each row, or on the sheet of the one with `key`, whose first ones stand at its foot. */
  buttons(entity: Entity, key?: string): Block[] {
    return this.of(entity, 'actions').map(({ spot, name, action: { title = name, icon, confirm, destructive } }, at) => block('button', new Loan(spot.id, spot.toml).named(name), {
      title, icon, confirm, scope: key === undefined ? 'item' : 'spot', pin: key !== undefined && at < BUTTONS ? 'bottom' : undefined, close: 'false', destructive: destructive ? 'true' : undefined,
      ...(key === undefined ? {} : { [`data.${entity.field}`]: key }),
    }))
  }
}
