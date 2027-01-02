import type { Entity } from '../entities/entity.ts'
import type { Offers } from '../entities/offers.ts'
import { type Block, id, value, word } from '../frame/blocks.ts'
import type { Field } from '../frame/lines.ts'
import { refusalOf } from '../refusal.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { guestRoute } from './guest-route.ts'
import { type About, block, Loan, pushed, withLines } from './loan.ts'

/** How long a sheet waits for its sections before it shows without the slow ones, and before one counts as failed, in milliseconds. */
const SOON = 100
const LONG = 10_000

/** The list that holds the sections of a sheet that prints none. */
const LIST = 'sections'

/** A section that an action of another spot fills, in the place of the box that asks for it: its rows, or why they didn't come; nothing yet when it's slow. */
type Section = { box: string; spot?: Spot; action: string; title?: string; blocks?: Block[]; error?: string }

/** The entity that a sheet is about. */
export type Subject = { entity: Entity; key: string }

/** Runs `action` of `spot` with the lines `fields`, and gives the frame that it prints. */
export type Run = (spot: Spot, action: string, fields: Field[]) => Promise<string>

/** Whether `read` has a box that another spot fills. */
export const hasSections = (read: Block[]) => read.some((each) => value(each, 'from') !== undefined)

const isRow = (each: Block) => word(each) === 'item'
const isOfRows = (each: Block) => word(each) === 'button' && value(each, 'scope') !== 'spot'

/** The sheet `sheet` of the spot `host`, whose boxes with `from` other spots fill: one action, or each spot that knows what the sheet is about and isn't named yet. */
export class Sections {
  private readonly call: Call
  private readonly host: Spot
  private readonly sheet: Block[]
  private readonly subjects: Subject[]
  private readonly offers: Offers
  private readonly run: Run

  constructor(call: Call, host: Spot, sheet: Block[], subjects: Subject[], offers: Offers, run: Run) {
    this.call = call
    this.host = host
    this.sheet = sheet
    this.subjects = subjects
    this.offers = offers
    this.run = run
  }

  /** The sheet with what each spot says, which is asked once. When one is slow, `soon` gets the sheet as it stands until then. */
  async filled(fields: Field[], query: string, soon?: (sheet: Block[]) => void): Promise<Block[]> {
    const sections = this.asked
    const work = Promise.all(sections.map(async (section, at) => { sections[at] = await this.answered(section, fields) }))
    const early = soon && setTimeout(() => soon(this.with(sections, query)), SOON)
    await work
    clearTimeout(early)
    return this.with(sections, query)
  }

  /** The sections that the boxes ask for, less those that the caller may not see. */
  private get asked(): Section[] {
    const { server: { spots, access }, caller } = this.call
    const boxes = this.sheet.flatMap((each) => { const from = value(each, 'from'); return from === undefined ? [] : [{ box: id(each), title: value(each, 'title'), from }] })
    const named = new Set(boxes.map(({ from }) => from))
    return boxes.flatMap(({ box, title, from }): Section[] => {
      const [name, action] = from.split('.')
      if (action === undefined) {
        const subject = this.subjects.find(({ entity }) => entity.name === name)
        if (!subject) return [{ box, action: '', title, error: `from = ${name} needs entity.${name} on the frame of the sheet.` }]
        return this.offers.of(subject.entity, 'facts').filter(({ spot, name: each }) => spot !== this.host && !named.has(`${spot.id}.${each}`)).map(({ spot, name: each }) => ({ box, spot, action: each }))
      }
      const spot = Object.hasOwn(spots, name) ? spots[name] : undefined
      if (!spot?.actions.includes(action)) return [{ box, action, title, error: `This server has no action ${from}.` }]
      return access.allows(caller, spot.id, { action }) ? [{ box, spot, action, title }] : []
    })
  }

  /** What the sheet is about that `action` of `spot` takes. */
  private about(spot: Spot, action: string): About & { name: string } | undefined {
    const subject = this.subjects.find(({ entity }) => spot.toml.actions[action]?.takes?.includes(entity.name))
    return subject && { field: subject.entity.field, name: subject.entity.name, key: subject.key }
  }

  private async answered(section: Section, fields: Field[]): Promise<Section> {
    const { spot, action } = section
    if (!spot) return section
    const loan = new Loan(spot.id, spot.toml)
    const about = this.about(spot, action)
    let timer: ReturnType<typeof setTimeout> | undefined
    const late = new Promise<Section>((resolve) => { timer = setTimeout(() => resolve({ ...section, error: 'It took too long.' }), LONG) })
    const work = this.run(spot, action, loan.returned(fields, action, '', about && { [about.name]: about.key })).then((text): Section => ({ ...section, blocks: loan.lent(text, about) }), (error): Section => {
      if (!refusalOf(error)) console.error(error)
      return { ...section, error: error instanceof Error ? error.message : String(error) }
    })
    return Promise.race([work, late]).finally(() => clearTimeout(timer))
  }

  /** The sheet with what came of `sections`; in a search for `query`, only the rows that it finds. */
  private with(sections: Section[], query: string): Block[] {
    const list = this.sheet.find((each) => word(each) === 'items' && value(each, 'from') === undefined)
    const held = list ? id(list) : LIST
    const buttons = sections.flatMap((section) => (section.blocks ?? []).filter((each) => word(each) === 'button').map((each) => ({ section, button: value(each, 'scope') === undefined ? withLines(each, { scope: 'item' }) : each })))
    const own = this.sheet.filter(isOfRows).map(id)
    const hiding = (row: Block, of?: Section) => withLines(row, { hides: [...(of ? own : []), ...buttons.filter(({ section, button }) => section !== of && isOfRows(button)).map(({ button }) => id(button))] })
    const rowsOf = (section: Section) => this.rows(section, held, query).map((row) => (value(row, 'variant') === 'heading' ? withLines(row, { hides: [...own, ...buttons.filter(({ button }) => isOfRows(button)).map(({ button }) => id(button))] }) : hiding(row, section)))
    const first = this.sheet.findIndex((each) => isRow(each) || value(each, 'from') !== undefined)
    const sheet = this.sheet.flatMap((each, at) => {
      const start = at === first && !list ? [block('box', held, { role: 'list', recents: 'false' })] : []
      if (value(each, 'from') !== undefined) return [...start, ...sections.filter(({ box }) => box === id(each)).flatMap(rowsOf)]
      if (each === list) return [withLines(each, { recents: 'false' })]
      if (!isRow(each)) return [each]
      return [...start, hiding(value(each, 'parent') === undefined ? withLines(each, { parent: held }) : each)]
    })
    return [...sheet, ...buttons.map(({ button }) => button)]
  }

  /** The heading of one section and its rows, or that it has none, so each section keeps its place from the first answer on; in a search, only a section with rows that it finds. */
  private rows({ box, spot, action, title = spot?.facts.title, blocks: read, error }: Section, parent: string, query: string): Block[] {
    const of = spot?.id ?? box
    const opens = spot?.runs('show') && this.call.server.access.allows(this.call.caller, spot.id, { action: 'show' })
    const heading = block('item', `${of}-heading`, { parent, variant: 'heading', title: title ?? box, icon: spot?.facts.icon, ...(opens && title ? { action: pushed(guestRoute(of, ''), { title, query: spot && this.about(spot, action)?.key }) } : { selectable: 'false' }) })
    const said = (words: string, detail?: string, loading?: string) => [heading, block('item', `${of}-said`, { parent, title: words, detail, loading, selectable: 'false' })]
    if (error !== undefined) return said(`${title ?? box} didn’t answer`, error)
    if (!read) return said('Loading…', undefined, 'true')
    const items = read.filter((each) => isRow(each) && (!query || ['title', 'detail'].some((key) => value(each, key)?.toLowerCase().includes(query))))
    if (!items.length) return query ? [] : said('Nothing here')
    const loan = spot && new Loan(spot.id, spot.toml)
    return [heading, ...items.map((each) => {
      const [first, ...rest] = each.fields
      return { ...each, fields: [{ ...first, value: loan?.named(first.value) ?? first.value }, { key: 'parent', value: parent }, ...rest.filter(({ key }) => key !== 'parent')] }
    })]
  }
}
