import type { Frame } from '../../frame/frame.ts'
import type { Table } from '../../frame/html/table.ts'
import type { SheetWidth } from '../../frame/sheet-width.ts'
import { Latest } from '../latest.ts'
import type { Inputs } from '../remote-spots.ts'
import { tableWidths } from '../sizes.ts'
import { textWidth } from '../text-width.ts'
import type { AddedFiles } from './added-files.ts'
import { ColumnWidths } from './column-widths.ts'
import { LongList } from './long-list.ts'
import { RowSelection } from './row-selection.ts'
import { Sorting } from './sorting.ts'
import { TableLayout } from './table-layout.ts'

/** Counts the sheets of every spot, so a sheet of one never passes for one of another. */
let count = 0

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export class Sheet {
  readonly id = ++count
  readonly route: string
  readonly title?: string
  /** The inputs that say what the press that asked for its form acts on. */
  readonly about?: Inputs
  /** What runs once its form is saved. */
  readonly next?: () => void
  /** The rows that the person selected in its list. */
  readonly selection = new RowSelection()
  /** What it shows, once that came. */
  list?: LongList
  query: string
  readonly sorting = new Sorting()
  private readonly widths = new ColumnWidths(textWidth)
  /** Its table as it was last laid out, which holds until its rows or the window change. */
  private drawn?: { frame: Frame; room: number; table?: Table }
  private asked?: SheetWidth
  typed: Record<string, string[]> = {}
  /** The files that a person added to its form. */
  files?: AddedFiles
  error?: string
  /** The name of the row or the button that a person last had here. */
  chosen?: string
  readonly asks = new Latest()

  constructor({ route, title, about, next, frame, query = '' }: { route: string; title?: string; about?: Inputs; next?: () => void; frame?: Frame; query?: string }) {
    this.route = route
    this.title = title
    this.about = about
    this.next = next
    this.frame = frame
    this.query = query
  }

  get frame(): Frame | undefined {
    return this.list?.frame
  }

  set frame(frame: Frame | undefined) {
    this.list = frame && new LongList(frame)
  }

  /** What each ask for its rows says: where it is, and how the person sorted it. */
  get inputs(): Inputs {
    const { asked } = this.sorting
    return { 'openspot.route': this.route, ...(asked ? { 'openspot.sort': asked.text } : {}) }
  }

  /** How wide its frame asks it to be, or the one before when this one doesn't say, as for a search. */
  private get asksWidth(): SheetWidth | undefined {
    this.asked = this.frame?.width ?? this.asked
    return this.asked
  }

  /** The table that its list is in a window `room` wide, with the column that its spot is asked to sort by now. */
  table(room: number): Table | undefined {
    const { frame, asksWidth } = this
    if (!frame?.columns) return undefined
    if (this.drawn?.frame !== frame || this.drawn.room !== room) {
      this.widths.read(frame.columns.all, frame.laid.rows)
      this.drawn = { frame, room, table: new TableLayout(frame.columns, this.widths, { selects: frame.selects }).table(tableWidths(room, asksWidth)) }
    }
    const { table } = this.drawn
    return table && { ...table, asked: this.sorting.pending?.key }
  }

  /** How wide it is in a window `room` wide, in points, unless it's as wide as any. */
  width(room: number): number | undefined {
    const { asksWidth } = this
    return this.table(room)?.width ?? (asksWidth && tableWidths(room, asksWidth)[0])
  }
}
