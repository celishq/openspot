/** What `[entities.<name>]` of `server.toml` says of a thing that several spots know about, such as a customer: its words, what its key looks like, and the spot that lists them all. */
export interface EntityFacts {
  title: string
  detail?: string
  icon?: string
  /** The pattern that a whole key fits. */
  key: string
  /** Whether two keys that differ only in case are one. */
  isLoose?: boolean
  list?: string
}

/** The kinds of value that an action takes anywhere, so no entity has the name of one. */
export const KINDS = ['image', 'video', 'audio', 'text', 'link', 'color', 'file', 'folder', 'spot']

/** What an email looks like. */
export const EMAIL = '[^\\s@]+@[^\\s@]+\\.[^\\s@]+'

/** A thing that several spots know about, by its name. */
export class Entity {
  readonly name: string
  readonly facts: EntityFacts

  constructor(name: string, facts: EntityFacts) {
    this.name = name
    this.facts = facts
  }

  /** The key that `text` is, when it's one. */
  keyIn(text: string): string | undefined {
    const { key, isLoose } = this.facts
    const read = isLoose ? text.trim().toLowerCase() : text.trim()
    return new RegExp(`^(?:${key})$`, 'u').test(read) ? read : undefined
  }

  /** The line of a row that says which one it's about. */
  get field(): string {
    return `entity.${this.name}`
  }
}
