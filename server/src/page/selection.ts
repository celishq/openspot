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
