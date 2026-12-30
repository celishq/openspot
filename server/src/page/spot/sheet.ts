import type { Block } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import type { Sort } from '../../frame/sort.ts'
import { Latest } from '../latest.ts'
import { textWidth } from '../text-width.ts'
import { ColumnWidths } from './column-widths.ts'
import { LongList } from './long-list.ts'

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
  /** How the person sorted its list, which its spot is asked for each time. */
  sort?: Sort
  readonly widths = new ColumnWidths(textWidth)
  typed: Record<string, string[]> = {}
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
}
