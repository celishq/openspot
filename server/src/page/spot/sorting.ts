import type { Sort } from '../../frame/sort.ts'

/** The order that a person asked for the list of a sheet, and whether its spot still has to answer. */
export class Sorting {
  asked?: Sort
  isWaiting = false

  /** What the spot is asked for right now. */
  get pending(): Sort | undefined {
    return this.isWaiting ? this.asked : undefined
  }

  ask(sort: Sort): void {
    this.asked = sort
    this.isWaiting = true
  }

  land(): void {
    this.isWaiting = false
  }

  /** Goes back to the order that the list still shows, so the next rows and the next search follow it. */
  fail(printed?: Sort): void {
    if (!this.isWaiting) return
    this.isWaiting = false
    this.asked = printed?.key ? printed : undefined
  }
}
