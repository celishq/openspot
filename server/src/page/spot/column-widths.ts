import type { Block } from '../../frame/blocks.ts'
import { type Column, type Columns, lines } from '../../frame/columns.ts'
import type { Table } from '../../frame/html/table.ts'
import type { Row } from '../../frame/tree.ts'

/** How wide `text` is in points, as a title of a column or as a cell. */
export type Measure = (text: string, isTitle: boolean) => number

/** The room between two columns, when they stand close and else, and at both sides of a row, in points. */
const CLOSE = 9
const GAP = 14
const SIDES = 52

/** How much smaller the text of a cell is where columns stand close: 12 points in place of 13. */
const SMALL = 12 / 13

/** The room between a sheet and its table, at both sides. */
const SHEET = 26

/** The room that the mark of a selected row takes before the first column. */
const MARK = 24

/** The widest that a column of words asks for, and the narrowest that it's cut to. */
const MOST = 200
const LEAST = 104

/** How many columns fit at least where a list is a table, unless it has fewer. */
const FEWEST = 4

/** How wide a title is on two lines, broken where that makes it narrowest. */
function brokenWidth(title: string, measure: (text: string) => number): number {
  const words = title.split(' ')
  return Math.min(...words.map((_, at) => Math.max(...[words.slice(0, at + 1), words.slice(at + 1)].map((part) => measure(part.join(' '))))))
}

/** How wide each column of a sheet is. A column only gets wider, so it holds still while a person searches. */
export class ColumnWidths {
  private readonly measure: Measure
  private readonly cells = new Map<string, number>()
  private readonly seen = new WeakSet<Block>()

  constructor(measure: Measure) {
    this.measure = measure
  }

  /** The columns in a sheet that is `width` wide, or up to `most` when they need it: on titles of one line where those fit, and else close together; nothing where too few would show. */
  table({ all, sort, fixed }: Columns, rows: Row[], width: number, { most = width, selects = false } = {}): Table | undefined {
    for (const { block } of rows) {
      if (this.seen.has(block)) continue
      this.seen.add(block)
      for (const column of all) {
        const widest = Math.max(0, ...lines(block, column).map((text) => this.measure(text, false)))
        this.cells.set(column.key, Math.max(this.cells.get(column.key) ?? 0, widest))
      }
    }
    const mark = selects ? MARK : 0
    const arrow = (text: string) => this.measure(sort ? `${text} ↓` : text, true)
    const roomy = this.laid(all, arrow, GAP, mark)
    const shows = roomy.columns.filter(({ least }, at) => roomy.columns.slice(0, at).reduce((sum, one) => sum + one.least + GAP, least) <= width - SIDES - mark).length
    if (shows < Math.min(FEWEST, all.length)) return undefined
    const first = (template: string[]) => template.map((one, at) => (at || !mark ? one : one.replace(/^(minmax\()?([\d.]+)px/, (_, open = '', px) => `${open}${Number(px) + mark}px`))).join(' ')
    const base = { columns: all, sort, isFixed: fixed !== undefined }
    if (roomy.least <= width) return { ...base, template: first(roomy.columns.map(({ isNumber, least, full }) => (isNumber ? `${full}px` : `minmax(${least}px,${full}fr)`))), width, isTight: false, scrolls: false }
    if (roomy.full <= most) return { ...base, template: first(roomy.columns.map(({ full }) => `minmax(${full}px,${full}fr)`)), width: roomy.full, isTight: false, scrolls: false }
    const tight = this.laid(all, (title) => brokenWidth(title, (text) => this.measure(text, true)), CLOSE, mark, SMALL)
    return { ...base, template: first(tight.columns.map(({ full }) => `minmax(${full}px,${full}fr)`)), width: Math.min(tight.full, most), isTight: true, scrolls: tight.full > most, across: tight.full - SHEET }
  }

  /** Each of `all` at its least and its full width, and the sheets that take them all so, with `gap` between two and `mark` before the first, and cells of `scale` their size. */
  private laid(all: Column[], titled: (title: string) => number, gap: number, mark: number, scale = 1) {
    const columns = all.map(({ key, title, isNumber }) => {
      const full = Math.max(titled(title), Math.ceil((this.cells.get(key) ?? 0) * scale))
      return isNumber ? { isNumber, least: full, full } : { isNumber, least: Math.min(full, LEAST), full: Math.min(full, MOST) }
    })
    const sheet = (of: 'least' | 'full') => columns.reduce((sum, column) => sum + column[of] + gap, SIDES + mark - gap)
    return { columns, least: sheet('least'), full: sheet('full') }
  }
}
