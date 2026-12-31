import type { Frame } from '../../frame/frame.ts'
import type { Table } from '../../frame/html/table.ts'
import { Latest } from '../latest.ts'
import type { Inputs } from '../remote-spots.ts'
import { textWidth } from '../text-width.ts'
import type { AddedFiles } from './added-files.ts'
import { ColumnWidths } from './column-widths.ts'
import { LongList } from './long-list.ts'
import { Selection } from './selection.ts'
import { Sorting } from './sorting.ts'

/** Counts the sheets of every spot, so a sheet of one never passes for one of another. */
let count = 0

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export class Sheet {
  readonly id = ++count
  readonly route: string
  readonly title?: string
  /** The inputs that say what the press that asked for its form acts on. */
  readonly about?: Inputs
  /** Whether it waits for every part of a page that several spots make, since the slow ones are all that lack. */
  isWhole = false
  /** The rows that the person selected in its list. */
  readonly selection = new Selection()
  /** What it shows, once that came. */
  list?: LongList
  query: string
  readonly sorting = new Sorting()
  private readonly widths = new ColumnWidths(textWidth)
  typed: Record<string, string[]> = {}
  /** The files that a person added to its form. */
  files?: AddedFiles
  error?: string
  /** The name of the row or the button that a person last had here. */
  chosen?: string
  readonly asks = new Latest()

  constructor({ route, title, about, frame, query = '' }: { route: string; title?: string; about?: Inputs; frame?: Frame; query?: string }) {
    this.route = route
    this.title = title
    this.about = about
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

  /** The columns of its list when it's `width` wide, or up to `most` when they need it, with the one that its spot is asked to sort by now. */
  table(width: number, most?: number): Table | undefined {
    const { frame } = this
    const table = frame?.columns && this.widths.table(frame.columns, frame.laid.rows, width, { most, selects: frame.selects })
    return table && { ...table, asked: this.sorting.pending?.key }
  }
}
