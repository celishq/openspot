import type { Answer } from '../../frame/answer.ts'
import { id, value } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'

/** Asks the spot for the rows after the one with the id `after`. */
export type NextRows = (after: string) => Promise<Answer>

/** How many times a list that is read again asks for the rows after its first ones. */
const REFILLS = 10

/** The rows of a sheet that have come, and how they go on: the next ones are coming, there are none, or why they didn't come. */
export class LongList {
  readonly frame: Frame
  isComing = false
  /** Whether the next ones take so long that it says so. */
  isSlow = false
  isWhole = false
  /** Whether a person has typed another text than the one it was found for. */
  isOutdated = false
  error?: string

  constructor(frame: Frame) {
    this.frame = frame
  }

  /** The id of its last row that scrolls, as a pinned one stays at the edge whatever comes. */
  private get last(): string | undefined {
    const row = this.frame.tree.rows.findLast(({ block }) => !value(block, 'pin'))
    return row && id(row.block)
  }

  private get count(): number {
    return this.frame.tree.rows.length
  }

  /** Whether it can have more rows, and nobody asked for them yet. */
  get goesOn(): boolean {
    return !this.isComing && !this.isWhole && !this.isOutdated && !this.error && !this.frame.isForm && this.last !== undefined
  }

  /** It as it shows while the rows for another text are found; why the last search failed stays until then. */
  outdated(): LongList {
    const list = new LongList(this.frame)
    list.isOutdated = true
    if (this.isOutdated) list.error = this.error
    return list
  }

  /** The list with the next rows, or this one when none came. */
  async next(ask: NextRows): Promise<LongList> {
    if (this.last === undefined) return this
    this.isComing = true
    this.error = undefined
    const answer = await ask(this.last)
    this.isComing = false
    this.isSlow = false
    if (answer.kind === 'error') {
      this.error = answer.text
      return this
    }
    const list = new LongList(answer.kind === 'frame' ? this.frame.withRows(answer.text) : this.frame)
    if (list.count > this.count) return list
    this.isWhole = true
    return this
  }

  /** The list with as many rows as `shown` has, as far as `REFILLS` goes, so a person who scrolled keeps their place. One that ends where `shown` ended for good has no more either. */
  async filled(shown: LongList | undefined, ask: NextRows): Promise<LongList> {
    let list: LongList = this
    for (let asked = 0; shown && asked < REFILLS && list.count < shown.count; asked++) {
      const next = await list.next(ask)
      if (next === list) break
      list = next
    }
    if (shown?.isWhole && list.last === shown.last) list.isWhole = true
    return list
  }
}
