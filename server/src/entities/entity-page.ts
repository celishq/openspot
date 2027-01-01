import { type Block, id, value, word } from '../frame/blocks.ts'
import type { Field } from '../frame/lines.ts'
import { refusalOf } from '../refusal.ts'
import type { Spot } from '../spots/spot.ts'
import type { Entity } from './entity.ts'
import { block, NAMED } from './loan.ts'
import type { Offer, Offers } from './offers.ts'

/** How long a page waits for its spots before it shows without the slow ones, and before one counts as failed, in milliseconds. */
const SOON = 400
const LONG = 10_000

/** What one spot knows of an entity: its rows, or why they didn't come; nothing yet when it's slow. */
type Part = { offer: Offer; blocks?: Block[]; error?: string }

/** Runs `action` of `spot` with the lines `fields`, and gives the frame that it prints. */
export type Run = (spot: Spot, action: string, fields: Field[]) => Promise<string>

/** The page of the `entity` with `key`: a section for each spot that knows it, and in the menu what each spot does with it. */
export class EntityPage {
  private readonly entity: Entity
  private readonly key: string
  private readonly offers: Offers
  private readonly run: Run

  constructor(entity: Entity, key: string, offers: Offers, run: Run) {
    this.entity = entity
    this.key = key
    this.offers = offers
    this.run = run
  }

  /** What it shows. Each spot is asked once. When one is slow, `soon` gets the page as it stands until then. */
  async blocks(fields: Field[], soon?: (page: Block[]) => void): Promise<Block[]> {
    const parts: Part[] = this.offers.of(this.entity, 'facts').map((offer) => ({ offer }))
    const work = Promise.all(parts.map(async (part, at) => { parts[at] = await this.part(part.offer, fields) }))
    const early = soon && setTimeout(() => soon(this.of(parts)), SOON)
    await work
    clearTimeout(early)
    return this.of(parts)
  }

  /** The page from what came of its `parts`. */
  private of(parts: Part[]): Block[] {
    const { entity, key } = this
    const heads = parts.map(({ blocks = [] }) => blocks.find((each) => each.fields[0].key === 'frame'))
    const name = heads.map((head) => head && value(head, 'name')).find(Boolean)
    const buttons = parts.flatMap(({ offer, blocks = [] }) => blocks.filter((each) => word(each) === 'button').map((each) => ({ of: offer, block: each })))
    const sections = parts.flatMap((part, at) => this.section(part, heads[at], buttons.filter(({ of, block: each }) => of !== part.offer && value(each, 'scope') !== 'spot').map(({ block: each }) => id(each))))
    return [
      block('frame', '', { title: name ?? key, detail: name === undefined ? undefined : key, icon: entity.facts.icon }),
      block('box', 'parts', { role: 'list' }),
      ...(sections.length ? sections : [block('item', 'none', { parent: 'parts', title: `No spot knows this ${entity.name}`, selectable: 'false' })]),
      ...buttons.map(({ block: each }) => (value(each, 'scope') === undefined ? { ...each, fields: [...each.fields, { key: 'scope', value: 'item' }] } : each)),
      ...this.offers.buttons(entity, 'spot'),
    ]
  }

  private async part(offer: Offer, fields: Field[]): Promise<Part> {
    const { entity, key } = this
    const { spot, name } = offer
    const loan = this.offers.loan(spot, key)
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
}
