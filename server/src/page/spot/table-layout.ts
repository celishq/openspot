import type { Columns } from '../../frame/columns.ts'
import type { Table } from '../../frame/html/table.ts'
import type { ColumnWidths } from './column-widths.ts'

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

/** How the columns of a list lie in a sheet: with room between them, close together, or wider than the sheet, which then scrolls. */
export class TableLayout {
  private readonly columns: Columns
  private readonly widths: ColumnWidths
  /** The room before the first column, for the marks of selected rows. */
  private readonly mark: number

  constructor(columns: Columns, widths: ColumnWidths, { selects = false } = {}) {
    this.columns = columns
    this.widths = widths
    this.mark = selects ? MARK : 0
  }

  /** The table in a sheet that takes the first of `widths`, the least first, that its columns fit: on titles of one line where those do, and else close together; nothing where too few would show. */
  table(widths: number[]): Table | undefined {
    const [width] = widths
    const most = widths[widths.length - 1]
    const first = (full: number) => widths.find((each) => each >= full) ?? most
    const { columns: { all, sort, pinned }, mark } = this
    const arrow = (text: string) => this.widths.measure(sort ? `${text} ↓` : text, true)
    const roomy = this.laid(arrow, GAP)
    const shows = roomy.columns.filter(({ least }, at) => roomy.columns.slice(0, at).reduce((sum, one) => sum + one.least + GAP, least) <= width - SIDES - mark).length
    if (shows < Math.min(FEWEST, all.length)) return undefined
    const marked = (template: string[]) => template.map((one, at) => (at || !mark ? one : one.replace(/^(minmax\()?([\d.]+)px/, (_, open = '', px) => `${open}${Number(px) + mark}px`))).join(' ')
    const base = { columns: all, sort, isPinned: pinned !== undefined }
    if (roomy.least <= width) return { ...base, template: marked(roomy.columns.map(({ isNumber, least, full }) => (isNumber ? `${full}px` : `minmax(${least}px,${full}fr)`))), width, isTight: false, scrolls: false }
    if (roomy.full <= most) return { ...base, template: marked(roomy.columns.map(({ full }) => `minmax(${full}px,${full}fr)`)), width: first(roomy.full), isTight: false, scrolls: false }
    const tight = this.laid((title) => brokenWidth(title, (text) => this.widths.measure(text, true)), CLOSE, SMALL)
    return { ...base, template: marked(tight.columns.map(({ full }) => `minmax(${full}px,${full}fr)`)), width: first(tight.full), isTight: true, scrolls: tight.full > most, across: tight.full - SHEET }
  }

  /** Each column at its least and its full width, and the sheets that take them all so, with `gap` between two and cells of `scale` their size. */
  private laid(titled: (title: string) => number, gap: number, scale = 1) {
    const columns = this.columns.all.map((column) => {
      const { title, isNumber } = column
      const full = Math.max(titled(title), Math.ceil(this.widths.of(column) * scale))
      return isNumber ? { isNumber, least: full, full } : { isNumber, least: Math.min(full, LEAST), full: Math.min(full, MOST) }
    })
    const sheet = (of: 'least' | 'full') => columns.reduce((sum, column) => sum + column[of] + gap, SIDES + this.mark - gap)
    return { columns, least: sheet('least'), full: sheet('full') }
  }
}
