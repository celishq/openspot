import type { Block } from '../../frame/blocks.ts'
import { type Column, lines } from '../../frame/columns.ts'
import type { Row } from '../../frame/tree.ts'

/** How wide `text` is in points, as a title of a column or as a cell. */
export type Measure = (text: string, isTitle: boolean) => number

/** How wide the cells of each column of a sheet are. A column only gets wider, so it holds still while a person searches. */
export class ColumnWidths {
  readonly measure: Measure
  private readonly cells = new Map<string, number>()
  private readonly seen = new WeakSet<Block>()

  constructor(measure: Measure) {
    this.measure = measure
  }

  /** Measures what `rows` say in each of `columns`, each row once. */
  read(columns: Column[], rows: Row[]): void {
    for (const { block } of rows) {
      if (this.seen.has(block)) continue
      this.seen.add(block)
      for (const column of columns) {
        const widest = Math.max(0, ...lines(block, column).map((text) => this.measure(text, false)))
        this.cells.set(column.key, Math.max(this.of(column), widest))
      }
    }
  }

  /** The widest cell of the column. */
  of({ key }: Column): number {
    return this.cells.get(key) ?? 0
  }
}
