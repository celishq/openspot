import { type Block, id, PART_WORDS, value, word } from '../frame/blocks.ts'
import { finds } from '../frame/finds.ts'
import type { Spot } from '../spots/spot.ts'
import { block, Loan, withLines } from './loan.ts'

/** What asks for a section: the box in whose place it stands, the spot and its action that fill it, its title, and the command that its heading runs. */
export interface Asked {
  box: string
  action: string
  spot?: Spot
  title?: string
  opens?: string
}

/** The parts of a frame that a section has no place for. */
const ELSEWHERE = new Set([...PART_WORDS, 'out'].filter((each) => !['item', 'button', 'box'].includes(each)))

/** A part of a sheet that an action of another spot fills: it loads until that answers, and then it has rows, has none, or says why it failed. */
export class Section {
  readonly asked: Asked
  private answer?: Block[]
  private error?: string

  constructor(asked: Asked, error?: string) {
    this.asked = asked
    this.error = error
  }

  fill(answer: Block[]): void {
    const failed = answer.find((each) => word(each) === 'error')
    if (failed) this.fail(id(failed))
    else this.answer = answer
  }

  fail(error: string): void {
    this.error = error
  }

  /** The buttons that its spot lends, each for a row unless it says otherwise. */
  get buttons(): Block[] {
    return (this.answer ?? []).filter((each) => word(each) === 'button').map((each) => (value(each, 'scope') === undefined ? withLines(each, { scope: 'item' }) : each))
  }

  /** Its heading and its rows in the list `parent`, or a line that says how it stands, so it keeps its place from the first answer on; in a search for `query`, nothing when it has no row for that. */
  rows(parent: string, query: string): Block[] {
    const { box, spot, action, title = spot?.facts.title ?? box, opens } = this.asked
    const name = spot ? `${spot.id}.${action}` : box
    const heading = block('item', `${name}-heading`, { parent, variant: 'heading', title, icon: spot?.facts.icon, ...(opens ? { action: opens } : { selectable: 'false' }) })
    const said = (words: string, more: { detail?: string; loading?: string } = {}) => [heading, block('item', `${name}-said`, { parent, title: words, ...more, selectable: 'false' })]
    if (this.error !== undefined) return said(`${title} didn’t answer`, { detail: this.error })
    if (!this.answer) return said('Loading…', { loading: 'true' })
    const items = this.answer.filter((each) => word(each) === 'item')
    const other = this.answer.map(word).find((each) => each && ELSEWHERE.has(each))
    if (!items.length && other) return said(`${title} can’t show here`, { detail: `A section shows only items, and ${name} prints ${other}.` })
    const found = items.filter((each) => finds(each, query))
    if (!found.length) return query ? [] : said('Nothing here')
    const loan = spot && new Loan(spot.id, spot.toml)
    return [heading, ...found.map((each) => {
      const [first, ...rest] = each.fields
      return { ...each, fields: [{ ...first, value: loan?.named(first.value) ?? first.value }, { key: 'parent', value: parent }, ...rest.filter(({ key }) => key !== 'parent')] }
    })]
  }
}
