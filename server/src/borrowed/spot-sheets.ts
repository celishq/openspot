import { Entities } from '../entities/entities.ts'
import { type Block, blocks, id, value, values, word } from '../frame/blocks.ts'
import { type Field, frameOf } from '../frame/lines.ts'
import { Refusal } from '../refusal.ts'
import { ServerSheets } from '../sheets/server-sheets.ts'
import type { Soon } from '../sheets/sheet-answer.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { type Action, PARTS, SEARCH, TEXT_EVENT } from '../spots/spot-toml.ts'
import { stringify } from 'smol-toml'
import { decoded, guestOf } from './guest-route.ts'
import { type About, Loan, textOf, withLines } from './loan.ts'
import { hasSections, Sections } from './sections.ts'

const ROUTE = 'input.openspot.route'

const read = (fields: Field[], key: string) => fields.find((field) => field.key === key)?.value ?? ''

/** Whether the answer `text` is a sheet, and no form, output or failure. */
const isSheet = (text: string) => text.includes('=') && !/^(out|error|form)[.=]/.test(text)

/** The sheet `text` with only the rows that hold every word of `query`, for a spot that doesn't search its own. */
function found(text: string, query: string): string {
  const words = query.toLowerCase().split(/\s+/)
  return textOf(blocks(text).filter((each) => {
    if (word(each) !== 'item' || value(each, 'pin') !== undefined) return true
    const says = ['title', 'detail', 'keywords'].flatMap((key) => values(each, key)).concat(id(each)).join(' ').toLowerCase()
    return words.every((one) => says.includes(one))
  }))
}

/** The table of an action `name` in a `spot.toml`, with each input on a line of its own, as the app reads it. */
const actionToml = (name: string, { confirm, code, destructive, inputs }: Action) =>
  `\n[actions.${JSON.stringify(name)}]\n${stringify({ close: false, ...(confirm === undefined ? {} : { confirm }), ...(code === undefined ? {} : { code }), ...(destructive ? { destructive } : {}) })}${Object.entries(inputs)
    .map(([input, declared]) => `inputs.${JSON.stringify(input)} = { ${Object.entries(declared).map(([key, value]) => `${key} = ${JSON.stringify(value)}`).join(', ')} }\n`)
    .join('')}`

/**
 * The sheets of the spots of a server, as one caller opens them. A sheet of one spot can hold sections, actions and whole sheets of others.
 * Each of those runs as an action of its own spot, so a role, the log and a signature hold for it as when a person opens that spot.
 */
export class SpotSheets {
  private readonly call: Call
  private readonly id: string
  private readonly entities: Entities

  /** `id` is that of the request, from which each action of another spot takes its own. */
  constructor(call: Call, id: string) {
    this.call = call
    this.id = id
    this.entities = new Entities(call)
  }

  /** Whether `spot` has only what the sheets of others show, so it needs no place of its own. */
  isOnlyBorrowed(spot: Spot): boolean {
    return !spot.runs('show') && Object.values(spot.toml.actions).some(({ offers }) => offers?.length)
  }

  /** What the `spot.toml` of a spot with sections says more: what each action that others lend to its sheets takes. */
  lentToml(spot: Spot): string {
    const { spots, access } = this.call.server
    if (!spot.toml.hears.includes(PARTS)) return ''
    return Object.values(spots).filter((each) => each !== spot || this.entities.all.length).flatMap((each) => {
      const actions = Object.entries(each.toml.actions)
      if (!access.sees(this.call.caller, each.id) || !actions.some(([, { offers }]) => offers?.length)) return []
      const loan = new Loan(each.id, each.toml)
      return actions.map(([name, action]) => actionToml(loan.named(name), action))
    }).join('')
  }

  /** What `spot` answers for the lines `fields` of a call. `soon` gets what there is of a sheet whose sections are slow. */
  async answer(spot: Spot, fields: Field[], soon?: Soon): Promise<string> {
    const word = read(fields, 'arg')
    const target = spot.actions.includes(word) ? undefined : Loan.read(word)
    const guest = guestOf(read(fields, ROUTE))
    if (target) return this.acted(target, guest?.name === target.owner ? guest.route : '', fields)
    return guest ? this.visited(guest, fields, soon) : this.own(spot, fields, this.id, soon)
  }

  private spot(name: string): Spot {
    const { server: { spots, access }, caller } = this.call
    if (!Object.hasOwn(spots, name) || !access.sees(caller, name)) throw new Refusal(`This server has no spot ${name}.`, 404)
    return spots[name]
  }

  /** What an action of another spot does, on its own sheet `route`, with the one that the row, the button or the form of the press is about. */
  private async acted({ owner, action, key }: { owner: string; action: string; key?: string }, route: string, fields: Field[]): Promise<string> {
    const spot = this.spot(owner)
    const loan = new Loan(owner, spot.toml)
    const entity = this.entities.all.find(({ name }) => spot.toml.actions[action]?.takes?.includes(name))
    const named = entity?.keyIn(key ?? read(fields, `input.openspot.item.data.${entity.field}`))
    const about: About | undefined = entity && named !== undefined ? { field: entity.field, key: named } : undefined
    const text = await this.own(spot, loan.returned(fields, action, route, entity && about ? { [entity.name]: about.key } : {}), `${this.id}/${owner}.${action}`)
    return text.includes('=') && !/^(out|error)[.=]/.test(text) ? textOf(loan.lent(text, about)) : text
  }

  /** The sheet of another spot in the place of one of this. */
  private async visited({ name, route }: { name: string; route: string }, fields: Field[], soon?: Soon): Promise<string> {
    const spot = this.spot(name)
    const loan = new Loan(name, spot.toml)
    const { title, icon } = spot.facts
    const headed = (block: Block) => (block.fields[0].key === 'frame' ? withLines(block, { ...(value(block, 'title') === undefined && !route ? { title } : {}), ...(icon && value(block, 'icon') === undefined ? { icon } : {}) }) : block)
    const lent = (text: string) => (isSheet(text) ? textOf(loan.lent(text).map(headed)) : text)
    const word = read(fields, 'arg')
    const isFiltered = word === TEXT_EVENT && !spot.runs(TEXT_EVENT)
    const asked = isFiltered ? 'show' : word
    const text = await this.own(spot, loan.returned(fields, asked, route), `${this.id}/${name}.${asked}`, soon && ((early) => soon(lent(early))))
    return lent(isFiltered && isSheet(text) ? found(text, read(fields, 'input.openspot.value')) : text)
  }

  private async own(spot: Spot, given: Field[], id: string, soon?: Soon): Promise<string> {
    const word = read(given, 'arg')
    const key = this.entities.opened(spot, decoded(read(given, ROUTE)))
    const fields = given.filter((field) => field.key !== `input.${PARTS}`).map((field) => (field.key === ROUTE && key !== undefined ? { ...field, value: key } : field))
    const text = await this.ran(spot, word, fields, id)
    if (word === SEARCH) return this.searched(spot, text, read(fields, 'input.openspot.query'))
    if (!isSheet(text)) return text
    const sheet = blocks(text)
    const done = (from: typeof sheet) => { const all = this.entities.joined(spot, from); return all === sheet ? text : textOf(all) }
    if (!hasSections(sheet)) return done(sheet)
    const query = word === TEXT_EVENT ? read(fields, 'input.openspot.value').trim().toLowerCase() : ''
    const sections = new Sections(this.call, spot, sheet, this.entities.subjects(sheet), this.entities.offers, (...asked) => this.ran(...asked, `${this.id}/${asked[0].id}.${asked[1]}`))
    return done(await sections.filled(fields, query, soon && ((early) => soon(done(early)))))
  }

  private searched(spot: Spot, text: string, query: string): string {
    if (!spot.facts.isSearched || !this.call.server.access.allows(this.call.caller, spot.id, { action: SEARCH }) || /^(out|error|form)[.=]/.test(text)) return text
    const rows = blocks(text)
    const all = this.entities.joined(spot, this.entities.found(spot, query, rows))
    return textOf(all)
  }

  /** The frame that `word` of `spot` prints for the lines `fields`. */
  private async ran(spot: Spot, word: string, fields: Field[], id: string): Promise<string> {
    const { server, caller } = this.call
    const input = spot.inputs(word, fields)
    return frameOf((await new ServerSheets(server, caller, spot).answer(word, input)) ?? await this.call.run(spot, input, { call: id, action: word }, fields))
  }
}
