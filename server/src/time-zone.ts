const MINUTE = 60_000

const UTC = 'UTC'

/** A time zone by its name, such as `Europe/Berlin`, UTC with none. */
export class TimeZone {
  readonly name: string
  private readonly format: Intl.DateTimeFormat

  constructor(name = UTC) {
    this.name = name
    this.format = new Intl.DateTimeFormat('en-US', { timeZone: name, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric' })
  }

  /** Whether there is a time zone `name`. */
  static has(name: string): boolean {
    try {
      return new TimeZone(name) !== undefined
    } catch {
      return false
    }
  }

  /** How far its clock is ahead of UTC at the minute `at`, in milliseconds. */
  offsetAt(at: number): number {
    const parts = Object.fromEntries(this.format.formatToParts(at).map(({ type, value }) => [type, Number(value)]))
    return Date.UTC(parts.year, parts.month - 1, parts.day, parts.hour, parts.minute) - Math.floor(at / MINUTE) * MINUTE
  }

  /** What its clock shows at `at`, as a date whose UTC parts say so. */
  clockAt(at: number): Date {
    return new Date(at + this.offsetAt(at))
  }

  /** The minute `at` on its clock, as words, which name UTC and no other zone. */
  wordsOf(at: number): string {
    return `${this.clockAt(at).toISOString().slice(0, 16).replace('T', ' ')}${this.name === UTC ? ' UTC' : ''}`
  }
}
