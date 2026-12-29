import { Latest } from '../latest.ts'
import type { Sheet } from './opened.ts'

/** The sheets of the open spot, in the order a person went through them: those behind the shown one, and those ahead that they came back from. */
export class Stack {
  sheets: Sheet[] = []
  /** The place of the shown sheet among them. */
  at = -1
  /** Counts the sheets of every stack, so a sheet of one spot never passes for one of another. */
  private static count = 0

  get shown(): Sheet | undefined {
    return this.sheets[this.at]
  }

  /** A new sheet, not on the stack yet. */
  make(given: Partial<Sheet> & { route: string }): Sheet {
    return { id: ++Stack.count, query: '', typed: {}, asks: new Latest(), ...given }
  }

  /** Puts `sheet` after the shown one, or in its place when it `replaces` it, and drops those ahead. */
  push(sheet: Sheet, replaces = false): void {
    this.sheets = [...this.sheets.slice(0, Math.max(replaces ? this.at : this.at + 1, 0)), sheet]
    this.at = this.sheets.length - 1
  }

  /** Goes `by` sheets forward, or back, and drops none; whether there is one. */
  turn(by: number): boolean {
    if (!by || !this.sheets[this.at + by]) return false
    this.at += by
    return true
  }

  /** Drops the shown sheet and those ahead, or every one over the first; whether there was one to drop. */
  pop(toRoot = false): boolean {
    if (this.at < 1) return false
    this.at = toRoot ? 0 : this.at - 1
    this.sheets = this.sheets.slice(0, this.at + 1)
    return true
  }

  clear(): void {
    this.sheets = []
    this.at = -1
  }
}
