import type { Block } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import type { Table } from '../../frame/html/table.ts'
import { Latest } from '../latest.ts'
import type { Inputs } from '../remote-spots.ts'
import { textWidth } from '../text-width.ts'
import type { AddedFiles } from './added-files.ts'
import { ColumnWidths } from './column-widths.ts'
import { LongList } from './long-list.ts'
import { Sorting } from './sorting.ts'

/** Counts the sheets of every spot, so a sheet of one never passes for one of another. */
let count = 0

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export class Sheet {
  readonly id = ++count
  readonly route: string
  readonly title?: string
  readonly item?: Block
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

  constructor({ route, title, item, frame, query = '' }: { route: string; title?: string; item?: Block; frame?: Frame; query?: string }) {
    this.route = route
    this.title = title
    this.item = item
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

  /** The columns of its list that fit when it's `width` wide, with the one that its spot is asked to sort by now. */
  table(width: number): Table | undefined {
    const { frame } = this
    const table = frame?.columns && this.widths.table(frame.columns, frame.laid.rows, width)
    return table && { ...table, asked: this.sorting.pending?.key }
  }
}
