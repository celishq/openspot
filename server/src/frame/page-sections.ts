import { type Block, id, isHeading, word } from './blocks.ts'

/** The sections of a page, each a small heading with the rows that follow it, and what else the page has. */
export class PageSections {
  readonly all: Block[][] = []
  readonly others: Block[] = []
  private readonly place: number

  constructor(read: Block[]) {
    let place: number | undefined
    let isInside = false
    for (const block of read) {
      const isRow = word(block) === 'item'
      const starts = isRow && isHeading(block)
      isInside = starts || (isRow && isInside)
      if (starts) {
        place ??= this.others.length
        this.all.push([block])
      } else if (isInside) this.all.at(-1)?.push(block)
      else this.others.push(block)
    }
    this.place = place ?? this.others.length
  }

  /** The section under the heading with the id `heading`. */
  named(heading: string): Block[] | undefined {
    return this.all.find(([first]) => id(first) === heading)
  }

  /** The page with `sections` in the place of its own. */
  replaced(sections: Block[]): Block[] {
    return [...this.others.slice(0, this.place), ...sections, ...this.others.slice(this.place)]
  }
}
