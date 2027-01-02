import { guestRoute } from '../borrowed/guest-route.ts'
import { block, Loan, pushed, withLines } from '../borrowed/loan.ts'
import type { Subject } from '../borrowed/sections.ts'
import { type Block, id, value, word } from '../frame/blocks.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { Entity } from './entity.ts'
import { Offers } from './offers.ts'

/** The entities of a server, and what each sheet of a spot offers for those that it names. */
export class Entities {
  readonly offers: Offers
  readonly all: Entity[]

  constructor(call: Call) {
    this.offers = new Offers(call)
    this.all = Object.entries(call.server.config.entities ?? {}).map(([name, facts]) => new Entity(name, facts))
  }

  /** The entities that the sheet `sheet` is about, as its frame says, each with its key. */
  subjects(sheet: Block[]): Subject[] {
    const head = sheet.find((each) => each.fields[0].key === 'frame')
    return this.all.flatMap((entity) => {
      const key = entity.keyIn((head && value(head, entity.field)) ?? '')
      return key === undefined ? [] : [{ entity, key }]
    })
  }

  /** The one that the sheet `route` of `spot` shows, when `spot` is where such an entity opens. */
  opened(spot: Spot, route: string): string | undefined {
    return this.all.filter(({ facts }) => facts.open === spot.id).map((entity) => entity.keyIn(route)).find((key) => key !== undefined)
  }

  /** The sheet `sheet` of `spot`, with what every spot does with the one that it's about, and with each one that a row of it is about. */
  joined(spot: Spot, sheet: Block[]): Block[] {
    const subjects = this.subjects(sheet)
    const others = this.all.filter((entity) => !subjects.some((each) => each.entity === entity) && sheet.some((each) => word(each) === 'item' && value(each, entity.field) !== undefined))
    const rows = others.reduce((read, entity) => this.named(spot, read, entity), sheet)
    return subjects.length ? rows.concat(subjects.flatMap(({ entity, key }) => this.offers.buttons(entity, key))) : rows
  }

  /** `sheet`, whose rows about an `entity` open it and offer what every spot does with it. */
  private named(spot: Spot, sheet: Block[], entity: Entity): Block[] {
    const opening = this.offers.opening(entity)
    const isHere = opening === spot
    const open = opening && !isHere ? [block('button', new Loan(opening.id, opening.toml).named('open'), { title: `Open ${entity.name.charAt(0).toUpperCase()}${entity.name.slice(1)}`, icon: opening.facts.icon, scope: 'item', close: 'false', action: pushed(guestRoute(opening.id, `{data.${entity.field}}`)) })] : []
    const buttons = [...open, ...this.offers.buttons(entity)]
    const rows = sheet.map((each) => {
      if (word(each) !== 'item') return each
      const key = entity.keyIn(value(each, entity.field) ?? '')
      if (key === undefined) return withLines(each, { hides: buttons.map(id) })
      return withLines(each, { keywords: key, [`data.${entity.field}`]: key, ...(isHere && value(each, 'action') === undefined ? { action: pushed(key, { title: value(each, 'title') }) } : {}) })
    })
    return [...rows, ...buttons]
  }

  /** What a search of the board for `query` finds in `spot`: its `rows`, after the one whose key that is when they don't have it. */
  found(spot: Spot, query: string, rows: Block[]): Block[] {
    const more = this.all.filter(({ facts }) => facts.open === spot.id).flatMap((entity) => {
      const key = entity.keyIn(query)
      if (key === undefined || rows.some((row) => entity.keyIn(value(row, entity.field) ?? '') === key)) return []
      return [block('item', key, { title: key, detail: `Open this ${entity.name}`, icon: spot.facts.icon, [entity.field]: key })]
    })
    const [head, ...rest] = rows
    return head?.fields[0].key === 'frame' ? [head, ...more, ...rest] : [...(more.length ? [block('frame', '')] : []), ...more, ...rows]
  }
}
