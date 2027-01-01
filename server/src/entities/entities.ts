import { type Block, blocks as blocksOf, id, value, word } from '../frame/blocks.ts'
import { type Field, frameOf } from '../frame/lines.ts'
import { stringify } from 'smol-toml'
import { ServerSheets } from '../sheets/server-sheets.ts'
import type { Soon } from '../sheets/sheet-answer.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { type Action, MORE_EVENT, PARTS, SEARCH, TEXT_EVENT } from '../spots/spot-toml.ts'
import { Entity } from './entity.ts'
import { EntityPage } from './entity-page.ts'
import { guestOf, guestRoute, routeOf, routeTo } from './entity-route.ts'
import { block, Loan, pushed, textOf } from './loan.ts'
import { Offers, tomlOf } from './offers.ts'

/** The table of an action `name` in a `spot.toml`, with each input on a line of its own, as the app reads it. */
const actionToml = (name: string, { confirm, code, destructive, inputs }: Action) =>
  `\n[actions.${JSON.stringify(name)}]\n${stringify({ close: false, ...(confirm === undefined ? {} : { confirm }), ...(code === undefined ? {} : { code }), ...(destructive ? { destructive } : {}) })}${Object.entries(inputs)
    .map(([input, declared]) => `inputs.${JSON.stringify(input)} = { ${Object.entries(declared).map(([key, value]) => `${key} = ${JSON.stringify(value)}`).join(', ')} }\n`)
    .join('')}`

/**
 * The entities of a server, as sheets that one caller opens: the list of them all, and the page of each, put together from what the caller's spots know and do.
 * Each part runs as an action of its own spot, so a role, the log and a signature hold for it as when a person opens that spot.
 */
export class Entities {
  private readonly call: Call
  private readonly id: string
  private readonly offers: Offers
  readonly all: Record<string, Entity>

  /** `id` is that of the request, from which each action that it runs takes its own. */
  constructor(call: Call, id: string) {
    this.call = call
    this.id = id
    this.offers = new Offers(call)
    this.all = Object.fromEntries(Object.entries(call.server.config.entities ?? {}).map(([name, facts]) => [name, new Entity(name, facts)]))
  }

  /** The entity called `name`, when there is one that the caller may see. */
  of(name: string): Entity | undefined {
    const entity = Object.hasOwn(this.all, name) ? this.all[name] : undefined
    return entity && this.isSeen(entity) ? entity : undefined
  }

  get seen(): Entity[] {
    return Object.values(this.all).filter((entity) => this.isSeen(entity))
  }

  /** Whether an entity shows what `spot` has, so the spot needs no place of its own: it lists that entity, or it shows nothing itself. */
  holds(spot: Spot): boolean {
    return this.seen.some((entity) => this.offers.listing(entity) === spot || (!spot.runs('show') && [...this.offers.of(entity, 'facts'), ...this.offers.of(entity, 'actions')].some((offer) => offer.spot === spot)))
  }

  private isSeen(entity: Entity): boolean {
    return this.offers.listing(entity) !== undefined || this.offers.of(entity, 'facts').length > 0
  }

  /** What a page needs to know of `entity` as a spot: its words, and each action that its sheets may press. */
  toml(entity: Entity): string {
    const { title, detail, icon } = entity.facts
    const list = this.offers.listing(entity)
    const actions = this.offers.spots(entity).flatMap((spot) => Object.entries(tomlOf(spot).actions).map(([name, action]) => actionToml(this.offers.loan(spot).named(name), action)))
    const hears = list ? tomlOf(list).hears.filter((event) => [TEXT_EVENT, MORE_EVENT].includes(event)) : []
    return stringify({ title, ...(detail ? { detail } : {}), ...(icon ? { icon } : {}), on: Object.fromEntries([...hears, SEARCH, PARTS].map((event) => [event, true])) }) + actions.join('')
  }

  /** What `word` answers on the sheets of `entity` for the lines `fields` of a call. `soon` gets what there is of a page whose parts are slow. */
  async answer(entity: Entity, fields: Field[], soon?: Soon): Promise<string> {
    const read = (key: string) => fields.find((field) => field.key === key)?.value ?? ''
    const word = read('arg')
    const { key: named, owner, inner } = routeOf(read('input.openspot.route'))
    const key = entity.keyIn(named || read(`input.openspot.item.data.${entity.field}`))
    const target = Loan.read(word)
    if (target) return this.act(entity, target, key, target.owner === owner ? inner : '', fields)
    if (word === SEARCH) return this.found(entity, read('input.openspot.query'), fields)
    if (!named) return this.listed(entity, word, fields)
    if (key === undefined) return textOf([block('frame', ''), block('item', 'none', { title: `This is no ${entity.name}`, selectable: 'false' })])
    const spot = owner ? this.call.server.spots[owner] : undefined
    if (spot) return this.lent(spot, key, word, this.offers.loan(spot, key).returned(fields, word, inner, { [entity.name]: key }))
    if (word === MORE_EVENT) return ''
    const text = read('input.openspot.value').toLowerCase().trim()
    const shown = (page: Block[]) => textOf(text ? page.filter((each) => id(each) === '' || each.fields[0].key !== 'item' || each.fields.some((field) => ['title', 'detail'].includes(field.key) && field.value.toLowerCase().includes(text))) : page)
    return shown(await new EntityPage(entity, key, this.offers, (...asked) => this.run(...asked)).blocks(fields, soon && ((page) => soon(shown(page)))))
  }

  private async run(spot: Spot, action: string, fields: Field[]): Promise<string> {
    const { server, caller } = this.call
    const input = spot.inputs(action, fields)
    return frameOf((await new ServerSheets(server, caller, spot).answer(action, input)) ?? await this.call.run(spot, input, { call: `${this.id}/${spot.id}.${action}`, action }, fields))
  }

  private async lent(spot: Spot, key: string, word: string, fields: Field[]): Promise<string> {
    return this.shown(await this.run(spot, word, fields), this.offers.loan(spot, key))
  }

  /** The frame or the form `text`, as it stands on the sheet of another; what holds neither stays. */
  private shown(text: string, loan: Loan): string {
    return /^(out|error)=/.test(text) || !text.includes('=') ? text : textOf(loan.lent(text))
  }

  /** Runs the action that a press on a sheet of `entity` names, on the one that the sheet or its row is about. */
  private async act(entity: Entity, { owner, action }: { owner: string; action: string }, key: string | undefined, route: string, fields: Field[]): Promise<string> {
    const { spots } = this.call.server
    if (!Object.hasOwn(spots, owner)) return ''
    const spot = spots[owner]
    return this.lent(spot, key ?? '', action, this.offers.loan(spot, key).returned(fields, action, route, key === undefined ? {} : { [entity.name]: key }))
  }

  /** The rows `read` of a list or a search, each of which opens the page of the one that it's about. */
  private opening(entity: Entity, read: Block[], hidden: string[] = []): Block[] {
    return read.map((each) => {
      if (word(each) !== 'item') return each
      const key = entity.keyIn(value(each, entity.field) ?? '')
      if (key === undefined) return { ...each, fields: [...each.fields, ...hidden.map((name) => ({ key: 'hides', value: name }))] }
      const action = pushed(routeTo(key), { title: value(each, 'title') })
      return { ...each, fields: [...each.fields.filter((field) => field.key !== 'action'), { key: 'action', value: action }, { key: `data.${entity.field}`, value: key }] }
    })
  }

  private async listed(entity: Entity, word: string, fields: Field[]): Promise<string> {
    const spot = this.offers.listing(entity)
    if (!spot) return word === 'show' ? textOf([block('frame', ''), block('item', 'none', { title: 'Search for one to open it', selectable: 'false' })]) : ''
    const loan = this.offers.loan(spot)
    const buttons = this.offers.buttons(entity, 'item')
    const rows = loan.lent(await this.run(spot, word, loan.returned(fields, word, '')))
    return textOf([...this.opening(entity, rows, buttons.map(id)), ...buttons])
  }

  /** What the board's search finds: the one whose key a person typed, then those that the listing spot finds. */
  private async found(entity: Entity, query: string, fields: Field[]): Promise<string> {
    const spot = this.offers.listing(entity)
    const rows = spot?.facts.isSearched && this.call.server.access.allows(this.call.caller, spot.id, { action: SEARCH }) ? this.opening(entity, this.offers.loan(spot).lent(await this.run(spot, SEARCH, fields))) : []
    const key = entity.keyIn(query)
    const isThere = rows.some((row) => value(row, `data.${entity.field}`) === key)
    return textOf([...(key === undefined || isThere ? [] : [block('item', key, { title: key, detail: `Open this ${entity.name}`, icon: entity.facts.icon, action: pushed(routeTo(key), { title: key }), [`data.${entity.field}`]: key })]), ...rows])
  }

  /** The frame `text` of any other spot, where each row about an entity also opens its page, and offers what every spot does with it. */
  joined(text: string): string {
    const entities = this.seen.filter(({ field }) => text.includes(`${field}=`))
    if (!entities.length || !/^(?!out=|error=|form=)/.test(text)) return text
    return textOf(entities.reduce((read, entity) => {
      const loan = this.guest(entity)
      const open = block('button', loan.named('open'), { title: `Open ${entity.name.charAt(0).toUpperCase()}${entity.name.slice(1)}`, icon: entity.facts.icon, scope: 'item', action: pushed(guestRoute(entity.name, `{data.${entity.field}}`)) })
      const names = [open, ...loan.lent(textOf(this.offers.buttons(entity, 'item')))]
      const rows = read.flatMap((each) => {
        if (word(each) !== 'item') return [each]
        const key = entity.keyIn(value(each, entity.field) ?? '')
        if (key === undefined) return [{ ...each, fields: [...each.fields, ...names.map((name) => ({ key: 'hides', value: id(name) }))] }]
        return [{ ...each, fields: [...each.fields, { key: `data.${entity.field}`, value: key }] }]
      })
      return [...rows, ...names]
    }, blocksOf(text)))
  }

  /** What a call to any other spot answers when it's about an entity that a row of that spot led to; nothing when it isn't. */
  async guests(fields: Field[], soon?: Soon): Promise<string | undefined> {
    const read = (key: string) => fields.find((field) => field.key === key)?.value ?? ''
    const guest = guestOf(read('input.openspot.route'))
    const target = Loan.read(read('arg'))
    const entity = this.of(guest?.name ?? target?.owner ?? '')
    if (!entity) return undefined
    const loan = this.guest(entity)
    return this.shown(await this.answer(entity, loan.returned(fields, target?.owner === entity.name ? target.action : read('arg'), guest?.route ?? ''), soon && ((text) => soon(this.shown(text, loan)))), loan)
  }

  private guest(entity: Entity): Loan {
    return new Loan(entity.name, (route) => guestRoute(entity.name, route))
  }
}
