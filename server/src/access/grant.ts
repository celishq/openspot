/** One thing that a role can run, as `can` of `server.toml` writes it: `*`, a spot, or one action as `<spot>.<action>`, each with ` through <spot>` when only that spot may call it. */
export class Grant {
  /** The spot it names, or none for `*`, which is every spot. */
  readonly spot?: string
  /** The action it names, or none for every word of the spot. */
  readonly action?: string
  /** The one spot that may call what it gives, or none when the person may. */
  readonly through?: string

  constructor(text: string) {
    const [what, through] = text.split(' through ')
    this.through = through
    if (what === '*') return
    const dot = what.indexOf('.')
    const action = dot < 0 ? '*' : what.slice(dot + 1)
    this.spot = dot < 0 ? what : what.slice(0, dot)
    this.action = action === '*' ? undefined : action
  }

  /** Whether it opens `spot`, or an action of it, to the person. */
  opens(spot: string): boolean {
    return this.through === undefined && this.holds(spot)
  }

  /** Whether it gives the person `action` of `spot` by name, or everything of the server. */
  names(spot: string, action: string): boolean {
    return this.opens(spot) && (this.spot === undefined || this.action === action)
  }

  /** Whether it lets its holder run `word` of `spot`, called by the spot `through` when it isn't the person. */
  allows(spot: string, word: string, through?: string): boolean {
    return (this.through === undefined || this.through === through) && this.holds(spot) && (this.action === undefined || this.action === word)
  }

  private holds(spot: string): boolean {
    return this.spot === undefined || this.spot === spot
  }
}
