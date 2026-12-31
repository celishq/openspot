import { type Block, blocks as blocksOf, id, value, word } from '../frame/blocks.ts'
import { type Field, frameOf } from '../frame/lines.ts'
import { stringify } from 'smol-toml'
import { refusalOf } from '../refusal.ts'
import { ServerSheets } from '../sheets/server-sheets.ts'
import type { Call } from '../spots/call.ts'
import type { Spot, SpotFacts } from '../spots/spot.ts'
import { type Action, MORE_EVENT, PARTS, SEARCH, SpotToml, TEXT_EVENT } from '../spots/spot-toml.ts'
import { Entity } from './entity.ts'
import { block, Loan, NAMED, pushed, textOf } from './loan.ts'

/** How long a sheet waits for the parts of its spots before it shows without the slow ones, and before one counts as failed, in milliseconds. */
const SOON = 400
const LONG = 10_000

/** How many actions stand as buttons on a page; the rest are in its menu. */
const BUTTONS = 3

/** What stands between the parts of a route: the key of an entity, the spot whose sheet it opens, and the route there. */
const PART = '~'

const tomls = new WeakMap<SpotFacts, SpotToml>()

function tomlOf({ facts }: Spot): SpotToml {
  const read = tomls.get(facts) ?? new SpotToml(facts.toml)
  tomls.set(facts, read)
  return read
}

/** An action that a spot offers for an entity. */
type Offer = { spot: Spot; name: string; action: Action }

/** Takes a frame that a later one replaces. */
export type Soon = (frame: string) => void

/** What one spot knows of an entity: its rows, or why they didn't come; nothing yet when it's slow. */
type Part = { offer: Offer; blocks?: Block[]; error?: string }

/**
 * The entities of a server, as sheets that one caller opens: the list of them all, and the page of each, put together from what the caller's spots know and do.
 * Each part runs as an action of its own spot, so a role, the log and a signature hold for it as when a person opens that spot.
 */
export class Entities {
  private readonly call: Call
  private readonly id: string
  readonly all: Record<string, Entity>

  /** `id` is that of the request, from which each action that it runs takes its own. */
  constructor(call: Call, id: string) {
    this.call = call
    this.id = id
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
    return this.seen.some((entity) => this.listOf(entity) === spot || (!spot.runs('show') && [...this.offers(entity, 'facts'), ...this.offers(entity, 'actions')].some((offer) => offer.spot === spot)))
  }

  private isSeen(entity: Entity): boolean {
    return this.listOf(entity) !== undefined || this.offers(entity, 'facts').length > 0
  }

  private listOf({ facts: { list } }: Entity): Spot | undefined {
    const { server: { spots, access }, caller } = this.call
    return list !== undefined && access.allows(caller, list, { action: 'show' }) ? spots[list] : undefined
  }

  /** The actions that take `entity` and offer `what`, of the spots that the caller may use, by the title of the spot, those that destroy something last. */
  private offers({ name }: Entity, what: 'facts' | 'actions'): Offer[] {
    const { server: { spots, access }, caller } = this.call
    return Object.values(spots).flatMap((spot) => Object.entries(tomlOf(spot).actions)
      .filter(([action, { takes, offers }]) => takes?.includes(name) && offers?.includes(what) && access.allows(caller, spot.id, { action }))
      .map(([action, declared]) => ({ spot, name: action, action: declared })))
      .sort((a, b) => Number(a.action.destructive) - Number(b.action.destructive) || a.spot.facts.title.localeCompare(b.spot.facts.title))
  }

  /** What a page needs to know of `entity` as a spot: its words, and each action that its sheets may press. */
  toml(entity: Entity): string {
    const { title, detail, icon } = entity.facts
    const list = this.listOf(entity)
    const spots = new Set([...(list ? [list] : []), ...this.offers(entity, 'facts').map(({ spot }) => spot), ...this.offers(entity, 'actions').map(({ spot }) => spot)])
    const actions = [...spots].flatMap((spot) => Object.entries(tomlOf(spot).actions).map(([name, { confirm, destructive, inputs }]) => [this.loan(spot).named(name), { close: false, ...(confirm === undefined ? {} : { confirm }), ...(destructive ? { destructive } : {}), inputs }] as const))
    const hears = list ? tomlOf(list).hears.filter((event) => [TEXT_EVENT, MORE_EVENT].includes(event)) : []
    return stringify({ title, ...(detail ? { detail } : {}), ...(icon ? { icon } : {}), on: Object.fromEntries([...hears, SEARCH, PARTS].map((event) => [event, true])), actions: Object.fromEntries(actions) })
  }

  /** The blocks of `spot` on the sheets of the one with `key`. */
  private loan(spot: Spot, key = ''): Loan {
    return new Loan(spot.id, (route) => [encodeURIComponent(key), spot.id, route].join(PART), tomlOf(spot))
  }

  /** What `word` answers on the sheets of `entity` for the lines `fields` of a call. `soon` gets what there is of a page whose parts are slow. */
  async answer(entity: Entity, fields: Field[], soon?: Soon): Promise<string> {
    const read = (key: string) => fields.find((field) => field.key === key)?.value ?? ''
    const word = read('arg')
    const [first, owner, ...rest] = read('input.openspot.route').split(PART)
    const route = rest.join(PART)
    const key = entity.keyIn(first ? decodeURIComponent(first) : read(`input.openspot.item.data.${entity.field}`))
    const target = Loan.read(word)
    if (target) return this.act(entity, target, key, target.owner === owner ? route : '', fields)
    if (word === SEARCH) return this.found(entity, read('input.openspot.query'), fields)
    if (!first) return this.listed(entity, word, fields)
    if (key === undefined) return textOf([block('frame', ''), block('item', 'none', { title: `This is no ${entity.name}`, selectable: 'false' })])
    const spot = owner ? this.call.server.spots[owner] : undefined
    if (spot) return this.lent(spot, key, word, this.loan(spot, key).returned(fields, word, route, { [entity.name]: key }))
    if (word === MORE_EVENT) return ''
    const text = read('input.openspot.value').toLowerCase().trim()
    const shown = (page: Block[]) => textOf(text ? page.filter((each) => id(each) === '' || each.fields[0].key !== 'item' || each.fields.some((field) => ['title', 'detail'].includes(field.key) && field.value.toLowerCase().includes(text))) : page)
    return shown(await this.page(entity, key, fields, soon && ((page) => soon(shown(page)))))
  }

  private async run(spot: Spot, action: string, fields: Field[]): Promise<string> {
    const { server, caller } = this.call
    const input = spot.inputs(action, fields)
    return frameOf((await new ServerSheets(server, caller, spot).answer(action, input)) ?? await this.call.run(spot, input, { call: `${this.id}/${spot.id}.${action}`, action }, fields))
  }

  private async lent(spot: Spot, key: string, word: string, fields: Field[]): Promise<string> {
    return this.shown(await this.run(spot, word, fields), this.loan(spot, key))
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
    return this.lent(spot, key ?? '', action, this.loan(spot, key).returned(fields, action, route, key === undefined ? {} : { [entity.name]: key }))
  }

  /** The buttons of what every spot does with `entity`, in the menu of a row or of a page, whose first ones also stand at its foot. */
  private acts(entity: Entity, scope: 'item' | 'spot'): Block[] {
    return this.offers(entity, 'actions').map(({ spot, name, action: { title = name, icon, confirm, destructive } }, at) => block('button', this.loan(spot).named(name), { title, icon, confirm, scope, pin: scope === 'spot' && at < BUTTONS ? 'bottom' : undefined, close: 'false', destructive: destructive ? 'true' : undefined }))
  }

  /** The rows `read` of a list or a search, each of which opens the page of the one that it's about. */
  private opening(entity: Entity, read: Block[], hidden: string[] = []): Block[] {
    return read.map((each) => {
      if (word(each) !== 'item') return each
      const key = entity.keyIn(value(each, entity.field) ?? '')
      if (key === undefined) return { ...each, fields: [...each.fields, ...hidden.map((name) => ({ key: 'hides', value: name }))] }
      const action = pushed(encodeURIComponent(key), { title: value(each, 'title') })
      return { ...each, fields: [...each.fields.filter((field) => field.key !== 'action'), { key: 'action', value: action }, { key: `data.${entity.field}`, value: key }] }
    })
  }

  private async listed(entity: Entity, word: string, fields: Field[]): Promise<string> {
    const spot = this.listOf(entity)
    if (!spot) return word === 'show' ? textOf([block('frame', ''), block('item', 'none', { title: 'Search for one to open it', selectable: 'false' })]) : ''
    const loan = this.loan(spot)
    const acts = this.acts(entity, 'item')
    const rows = loan.lent(await this.run(spot, word, loan.returned(fields, word, '')))
    return textOf([...this.opening(entity, rows, acts.map(id)), ...acts])
  }

  /** What the board's search finds: the one whose key a person typed, then those that the listing spot finds. */
  private async found(entity: Entity, query: string, fields: Field[]): Promise<string> {
    const spot = this.listOf(entity)
    const rows = spot?.facts.isSearched && this.call.server.access.allows(this.call.caller, spot.id, { action: SEARCH }) ? this.opening(entity, this.loan(spot).lent(await this.run(spot, SEARCH, fields))) : []
    const key = entity.keyIn(query)
    const isThere = rows.some((row) => value(row, `data.${entity.field}`) === key)
    return textOf([...(key === undefined || isThere ? [] : [block('item', key, { title: key, detail: `Open this ${entity.name}`, icon: entity.facts.icon, action: pushed(encodeURIComponent(key), { title: key }), [`data.${entity.field}`]: key })]), ...rows])
  }

  /**
   * The page of the one with `key`: a section for each spot that knows it, and in the menu what each spot does with it.
   * Each spot is asked once. When one is slow, `soon` gets the page as it stands until then.
   */
  private async page(entity: Entity, key: string, fields: Field[], soon?: (page: Block[]) => void): Promise<Block[]> {
    const parts: Part[] = this.offers(entity, 'facts').map((offer) => ({ offer }))
    const work = Promise.all(parts.map(async (part, at) => { parts[at] = await this.part(entity, part.offer, key, fields) }))
    const early = soon && setTimeout(() => soon(this.pageOf(entity, key, parts)), SOON)
    await work
    clearTimeout(early)
    return this.pageOf(entity, key, parts)
  }

  /** The page of the one with `key`, from what came of its `parts`. */
  private pageOf(entity: Entity, key: string, parts: Part[]): Block[] {
    const heads = parts.map(({ blocks = [] }) => blocks.find((each) => each.fields[0].key === 'frame'))
    const name = heads.map((head) => head && value(head, 'name')).find(Boolean)
    const buttons = parts.flatMap(({ offer, blocks = [] }) => blocks.filter((each) => word(each) === 'button').map((each) => ({ of: offer, block: each })))
    const sections = parts.flatMap((part, at) => this.section(part, heads[at], buttons.filter(({ of, block: each }) => of !== part.offer && value(each, 'scope') !== 'spot').map(({ block: each }) => id(each))))
    return [
      block('frame', '', { title: name ?? key, detail: name === undefined ? undefined : key, icon: entity.facts.icon }),
      block('box', 'parts', { role: 'list' }),
      ...(sections.length ? sections : [block('item', 'none', { parent: 'parts', title: `No spot knows this ${entity.name}`, selectable: 'false' })]),
      ...buttons.map(({ block: each }) => (value(each, 'scope') === undefined ? { ...each, fields: [...each.fields, { key: 'scope', value: 'item' }] } : each)),
      ...this.acts(entity, 'spot'),
    ]
  }

  private async part(entity: Entity, offer: Offer, key: string, fields: Field[]): Promise<Part> {
    const { spot, name } = offer
    const loan = this.loan(spot, key)
    let timer: ReturnType<typeof setTimeout> | undefined
    const late = new Promise<Part>((resolve) => { timer = setTimeout(() => resolve({ offer, error: 'It took too long.' }), LONG) })
    const work = this.run(spot, name, loan.returned(fields, name, '', { [entity.name]: key })).then((text): Part => ({ offer, blocks: loan.lent(text) }), (error): Part => {
      if (!refusalOf(error)) console.error(error)
      return { offer, error: error instanceof Error ? error.message : String(error) }
    })
    return Promise.race([work, late]).finally(() => clearTimeout(timer))
  }

  /** The section of one part, whose rows hide the buttons `others` of the other parts; none for a spot that knows nothing. */
  private section({ offer: { spot, action }, blocks, error }: Part, head: Block | undefined, others: string[]): Block[] {
    const box = `part-${spot.id}`
    const title = (head && value(head, 'title')) ?? action.title ?? spot.facts.title
    const said = (words: string, detail?: string, loading?: string) => [block('box', box, { parent: 'parts', title, loading }), block('item', `${box}-said`, { parent: box, title: words, detail, loading, selectable: 'false' })]
    if (error !== undefined) return said(`${spot.facts.title} didn’t answer`, error)
    if (!blocks) return said('Loading…', undefined, 'true')
    const items = blocks.filter((each) => word(each) === 'item')
    if (!items.length) return []
    return [block('box', box, { parent: 'parts', title }), ...items.map((each) => {
      const [first, ...rest] = each.fields
      return { ...each, fields: [{ ...first, value: `${spot.id}${NAMED}${first.value}` }, { key: 'parent', value: box }, ...rest.filter((field) => field.key !== 'parent'), ...others.map((name) => ({ key: 'hides', value: name }))] }
    })]
  }

  /** The frame `text` of any other spot, where each row about an entity also opens its page, and offers what every spot does with it. */
  joined(text: string): string {
    const entities = this.seen.filter(({ field }) => text.includes(`${field}=`))
    if (!entities.length || !/^(?!out=|error=|form=)/.test(text)) return text
    return textOf(entities.reduce((read, entity) => {
      const loan = this.guest(entity)
      const open = block('button', loan.named('open'), { title: `Open ${entity.name.charAt(0).toUpperCase()}${entity.name.slice(1)}`, icon: entity.facts.icon, scope: 'item', action: pushed(`${PART}${entity.name}${PART}{data.${entity.field}}`) })
      const names = [open, ...loan.lent(textOf(this.acts(entity, 'item')))]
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
    const [isGuest, name, ...rest] = read('input.openspot.route').split(PART)
    const target = Loan.read(read('arg'))
    const entity = this.of(isGuest === '' && name ? name : (target?.owner ?? ''))
    if (!entity) return undefined
    const loan = this.guest(entity)
    return this.shown(await this.answer(entity, loan.returned(fields, target?.owner === entity.name ? target.action : read('arg'), isGuest === '' && name ? rest.join(PART) : ''), soon && ((text) => soon(this.shown(text, loan)))), loan)
  }

  private guest(entity: Entity): Loan {
    return new Loan(entity.name, (route) => `${PART}${entity.name}${PART}${route}`)
  }
}
