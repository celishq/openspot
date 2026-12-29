import type { Sheet } from '../view.ts'

/** The sheets of the open spot, one over another; the last is the one shown. */
export class Stack {
  sheets: Sheet[] = []
  /** Counts the sheets of every stack, so a sheet of one spot never passes for one of another. */
  private static count = 0

  get shown(): Sheet | undefined {
    return this.sheets.at(-1)
  }

  /** Puts a sheet over the others, or in place of the last when it `replaces` it. */
  push(given: Partial<Sheet> & { route: string }, replaces = false): Sheet {
    const sheet: Sheet = { id: ++Stack.count, query: '', typed: {}, ...given }
    this.sheets = [...(replaces ? this.sheets.slice(0, -1) : this.sheets), sheet]
    return sheet
  }

  /** Takes the last sheet away, or every one over the first; whether there was one to take. */
  pop(toRoot = false): boolean {
    if (this.sheets.length < 2) return false
    this.sheets = this.sheets.slice(0, toRoot ? 1 : -1)
    return true
  }

  clear(): void {
    this.sheets = []
  }
}
