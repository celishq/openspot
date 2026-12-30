import type { Block } from '../../frame/blocks.ts'
import { cell, type Column, type Columns } from '../../frame/columns.ts'
import type { Table } from '../../frame/html/table.ts'
import type { Row } from '../../frame/tree.ts'

/** How wide `text` is in points, as a title of a column or as a cell. */
export type Measure = (text: string, isTitle: boolean) => number

/** The room between two columns and at both sides of a row, in points. */
const GAP = 14
const SIDES = 52

/** The widest that a column of words asks for, and the narrowest that it's cut to. */
const MOST = 200
const LEAST = 104

/** How many columns a table has at least, unless its list has fewer. */
const FEWEST = 4

/** How wide each column of a sheet is. A column only gets wider, so it holds still while a person searches. */
export class ColumnWidths {
  private readonly measure: Measure
  private readonly full = new Map<string, number>()
  private readonly seen = new WeakSet<Block>()

  constructor(measure: Measure) {
    this.measure = measure
  }

  private widen(key: string, width: number): void {
    this.full.set(key, Math.max(this.full.get(key) ?? 0, width))
  }

  /** The columns that fit in a sheet `width` wide, the first ones first; nothing when too few do. */
  table({ all, sort }: Columns, rows: Row[], width: number): Table | undefined {
    for (const column of all) this.widen(column.key, this.measure(sort ? `${column.title} ↓` : column.title, true))
    for (const { block } of rows) {
      if (this.seen.has(block)) continue
      this.seen.add(block)
      for (const column of all) this.widen(column.key, this.measure(cell(block, column), false))
    }
    let left = width - SIDES + GAP
    const columns: Column[] = []
    const template: string[] = []
    for (const column of all) {
      const { least, room } = this.room(column)
      left -= least + GAP
      if (left < 0) break
      columns.push(column)
      template.push(column.isNumber ? `${room}px` : `minmax(${least}px,${room}fr)`)
    }
    return columns.length < Math.min(FEWEST, all.length) ? undefined : { columns, template: template.join(' '), sort }
  }

  private room({ key, isNumber }: Column): { least: number; room: number } {
    const full = this.full.get(key) ?? 0
    return isNumber ? { least: full, room: full } : { least: Math.min(full, LEAST), room: Math.min(full, MOST) }
  }
}
