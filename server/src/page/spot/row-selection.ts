import { type Block, id } from '../../frame/blocks.ts'
import type { Inputs } from '../remote-spots.ts'
import { itemInputs } from './press.ts'

/** The rows of a sheet that a person selected for one action. They stay selected while a search hides them. */
export class RowSelection {
  private readonly rows = new Map<string, Block>()

  get size(): number {
    return this.rows.size
  }

  get ids(): ReadonlySet<string> {
    return new Set(this.rows.keys())
  }

  get blocks(): Block[] {
    return [...this.rows.values()]
  }

  /** What says to an action which rows it acts on: the ids of several, or all that one row says of itself. */
  get inputs(): Inputs {
    return this.size === 1 ? itemInputs(this.blocks[0]) : { 'openspot.item': [...this.rows.keys()] }
  }

  /** Selects `row`, or takes it out. */
  turn(row: Block): void {
    if (!this.rows.delete(id(row))) this.rows.set(id(row), row)
  }

  add(rows: Block[]): void {
    for (const row of rows) this.rows.set(id(row), row)
  }

  /** Reads each row again from what the list shows now. When those are all that there are, one that is gone is selected no more. */
  meet(shown: Block[], isAll: boolean): void {
    const now = new Map(shown.map((row) => [id(row), row]))
    for (const name of [...this.rows.keys()]) {
      const row = now.get(name)
      if (row) this.rows.set(name, row)
      else if (isAll) this.rows.delete(name)
    }
  }

  /** Takes out every row; whether there was one. */
  clear(): boolean {
    const had = this.size > 0
    this.rows.clear()
    return had
  }
}
