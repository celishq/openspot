/** The place `by` steps from `at` among `count`, as in the app: past an end it is the other one, unless the key is held. */
export function stepped(at: number, by: number, count: number, isRepeat: boolean): number {
  const to = at + by
  if (to >= 0 && to < count) return to
  return isRepeat ? at : to < 0 ? count - 1 : 0
}

/** What the arrows are on among some keys, which Return opens: the one a person went to, else the first. */
export class Selection {
  private picked?: string

  of(keys: string[]): string | undefined {
    return this.picked !== undefined && keys.includes(this.picked) ? this.picked : keys[0]
  }

  choose(key?: string): void {
    this.picked = key
  }
}
