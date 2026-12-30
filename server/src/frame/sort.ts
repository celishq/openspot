/** How a list is sorted, as a frame writes it: by a column, from its first value, or with a `-` before it from its last. */
export class Sort {
  readonly text: string

  constructor(text: string) {
    this.text = text
  }

  static by(key: string, isDown: boolean): Sort {
    return new Sort(isDown ? `-${key}` : key)
  }

  get isDown(): boolean {
    return this.text.startsWith('-')
  }

  /** The key of its column, empty when it's sorted by none. */
  get key(): string {
    return this.isDown ? this.text.slice(1) : this.text
  }
}
