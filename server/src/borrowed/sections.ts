import type { Entity } from '../entities/entity.ts'
import type { Offers } from '../entities/offers.ts'
import { type Block, id, isHeading, value, word } from '../frame/blocks.ts'
import type { Field } from '../frame/lines.ts'
import { Refusal, refusalOf } from '../refusal.ts'
import type { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { guestRoute } from './guest-route.ts'
import { type About, block, Loan, pushed, withLines } from './loan.ts'
import { Section } from './section.ts'

/** How long a sheet waits for its sections before it shows without the slow ones, and before one counts as failed, in milliseconds. */
const SOON = 100
const LONG = 10_000

/** The list that holds the sections of a sheet that prints none. */
const LIST = 'sections'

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
    const work = Promise.all(sections.map((section) => this.fill(section, fields)))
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
        if (!subject) return [new Section({ box, action: '', title }, `from = ${name} needs entity.${name} on the frame of the sheet.`)]
        return this.offers.of(subject.entity, 'facts').filter(({ spot, name: each }) => spot !== this.host && !named.has(`${spot.id}.${each}`)).map(({ spot, name: each }) => this.section(box, spot, each))
      }
      const spot = Object.hasOwn(spots, name) ? spots[name] : undefined
      if (!spot?.actions.includes(action)) return [new Section({ box, action, title }, `This server has no action ${from}.`)]
      return access.allows(caller, spot.id, { action }) ? [this.section(box, spot, action, title)] : []
    })
  }

  /** The section that `action` of `spot` fills, whose heading opens that spot for whom may see it. */
  private section(box: string, spot: Spot, action: string, title = spot.facts.title): Section {
    const canOpen = spot.runs('show') && this.call.server.access.allows(this.call.caller, spot.id, { action: 'show' })
    return new Section({ box, spot, action, title, opens: canOpen && title ? pushed(guestRoute(spot.id, ''), { title, query: this.about(spot, action)?.key }) : undefined })
  }

  /** What the sheet is about that `action` of `spot` takes. */
  private about(spot: Spot, action: string): About & { name: string } | undefined {
    const subject = this.subjects.find(({ entity }) => spot.toml.actions[action]?.takes?.includes(entity.name))
    return subject && { field: subject.entity.field, name: subject.entity.name, key: subject.key }
  }

  /** Gives `section` what its spot answers, or why that failed. */
  private async fill(section: Section, fields: Field[]): Promise<void> {
    const { spot, action } = section.asked
    if (!spot) return
    const loan = new Loan(spot.id, spot.toml)
    const about = this.about(spot, action)
    let timer: ReturnType<typeof setTimeout> | undefined
    const late = new Promise<never>((_, reject) => { timer = setTimeout(() => reject(new Refusal('It took too long.', 504)), LONG) })
    try {
      const text = await Promise.race([this.run(spot, action, loan.returned(fields, action, '', about && { [about.name]: about.key })), late])
      section.fill(loan.lent(text, about))
    } catch (error) {
      if (!refusalOf(error)) console.error(error)
      section.fail(error instanceof Error ? error.message : String(error))
    } finally {
      clearTimeout(timer)
    }
  }

  /** The sheet with what came of `sections`; in a search for `query`, only the rows that it finds. */
  private with(sections: Section[], query: string): Block[] {
    const list = this.sheet.find((each) => word(each) === 'items' && value(each, 'from') === undefined)
    const held = list ? id(list) : LIST
    const offered = new Map<Section | undefined, string[]>([[undefined, this.sheet.filter(isOfRows).map(id)], ...sections.map((section): [Section, string[]] => [section, section.buttons.filter(isOfRows).map(id)])])
    const hiding = (row: Block, of?: Section) => withLines(row, { hides: [...offered].filter(([each]) => isHeading(row) || each !== of).flatMap(([, names]) => names) })
    const first = this.sheet.findIndex((each) => isRow(each) || value(each, 'from') !== undefined)
    const sheet = this.sheet.flatMap((each, at) => {
      const start = at === first && !list ? [block('box', held, { role: 'list', recents: 'false' })] : []
      if (value(each, 'from') !== undefined) return [...start, ...sections.filter(({ asked: { box } }) => box === id(each)).flatMap((section) => section.rows(held, query).map((row) => hiding(row, section)))]
      if (each === list) return [withLines(each, { recents: 'false' })]
      if (!isRow(each)) return [each]
      return [...start, hiding(value(each, 'parent') === undefined ? withLines(each, { parent: held }) : each)]
    })
    return [...sheet, ...sections.flatMap(({ buttons }) => buttons)]
  }
}
