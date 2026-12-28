/** One thing that a role can run, as `can` of `server.toml` writes it: `*`, a spot, or one action as `<spot>.<action>`. */
export class Grant {
  /** The spot it names, or none for `*`, which is every spot. */
  readonly spot?: string
  /** The action it names, or none for every word of the spot. */
  readonly action?: string

  constructor(text: string) {
    if (text === '*') return
    const dot = text.indexOf('.')
    const action = dot < 0 ? '*' : text.slice(dot + 1)
    this.spot = dot < 0 ? text : text.slice(0, dot)
    this.action = action === '*' ? undefined : action
  }

  /** Whether it opens `spot`, or an action of it. */
  opens(spot: string): boolean {
    return this.spot === undefined || this.spot === spot
  }

  /** Whether it gives `action` of `spot` by name, or everything of the server. */
  names(spot: string, action: string): boolean {
    return this.spot === undefined || (this.spot === spot && this.action === action)
  }

  /** Whether it lets its holder run `word` of `spot`. */
  allows(spot: string, word: string): boolean {
    return this.opens(spot) && (this.action === undefined || this.action === word)
  }
}
