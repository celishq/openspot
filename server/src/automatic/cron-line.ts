import type { TimeZone } from '../time-zone.ts'

const MINUTE = 60_000
const HOUR = 60 * MINUTE
const DAY = 24 * HOUR
const RANGES = [[0, 59], [0, 23], [1, 31], [1, 12], [0, 7]] as const
const YEARS = 5 * 366 * DAY

/** The numbers that one field of a line names within `low` and `high`, or none when it isn't cron. */
function numbersOf(text: string, [low, high]: readonly [number, number]): Set<number> | undefined {
  const numbers = new Set<number>()
  for (const part of text.split(',')) {
    const [, from, to, step] = /^(\*|\d+)(?:-(\d+))?(?:\/(\d+))?$/.exec(part) ?? []
    if (from === undefined || (from === '*' && to !== undefined)) return undefined
    const start = from === '*' ? low : Number(from)
    const end = to !== undefined ? Number(to) : from === '*' || step !== undefined ? high : start
    const by = step === undefined ? 1 : Number(step)
    if (start < low || end > high || start > end || by < 1) return undefined
    for (let number = start; number <= end; number += by) numbers.add(number)
  }
  return numbers
}

/** A line of cron, such as `0 2 * * *`: the minutes, hours, days, months and weekdays at which it is due. */
export class CronLine {
  private readonly minutes: Set<number>
  private readonly hours: Set<number>
  private readonly days: Set<number>
  private readonly months: Set<number>
  private readonly weekdays: Set<number>
  private readonly isEither: boolean

  /** Throws when `text` isn't a line of cron. */
  constructor(text: string) {
    const parts = text.trim().split(/\s+/)
    const fields = RANGES.map((range, index) => numbersOf(parts[index] ?? '', range))
    if (parts.length !== RANGES.length || fields.includes(undefined)) throw new Error(`${text} is no line of cron. Write minute, hour, day, month and weekday, such as "0 9 * * 1-5".`)
    const [minutes, hours, days, months, weekdays] = fields as Set<number>[]
    this.minutes = minutes
    this.hours = hours
    this.days = days
    this.months = months
    this.weekdays = new Set([...weekdays].map((day) => day % 7))
    this.isEither = parts[2] !== '*' && parts[4] !== '*'
  }

  /**
   * The first time after `after` at which it is due on the clock of `zone`, or none within five years. When that clock goes forward over a time,
   * it is due right after; when it goes back over one, a line of fixed hours is due once.
   */
  next(after: number, zone: TimeZone): number | undefined {
    let at = Math.floor(after / MINUTE) * MINUTE + MINUTE
    while (at < after + YEARS) {
      const clock = zone.clockAt(at)
      if (this.hasFixedHours && this.wasSkipped(at, zone)) return at
      if (!this.hasDay(clock)) {
        const left = DAY - (clock.getUTCHours() * HOUR + clock.getUTCMinutes() * MINUTE)
        at += left > 2 * HOUR ? left - 2 * HOUR : Math.min(left, HOUR - clock.getUTCMinutes() * MINUTE)
      } else if (!this.hours.has(clock.getUTCHours())) at += HOUR - clock.getUTCMinutes() * MINUTE
      else if (!this.minutes.has(clock.getUTCMinutes()) || (this.hasFixedHours && this.isRepeated(at, zone))) at += MINUTE
      else return at
    }
    return undefined
  }

  private get hasFixedHours(): boolean {
    return this.hours.size < 24
  }

  private hasDay(clock: Date): boolean {
    const [isDay, isWeekday] = [this.days.has(clock.getUTCDate()), this.weekdays.has(clock.getUTCDay())]
    return this.months.has(clock.getUTCMonth() + 1) && (this.isEither ? isDay || isWeekday : isDay && isWeekday)
  }

  /** Whether the clock went forward to `at` over a time at which it is due. */
  private wasSkipped(at: number, zone: TimeZone): boolean {
    const before = zone.offsetAt(at - MINUTE)
    for (let left = zone.offsetAt(at) - before; left > 0; left -= MINUTE) {
      const clock = new Date(at + zone.offsetAt(at) - left)
      if (this.hasDay(clock) && this.hours.has(clock.getUTCHours()) && this.minutes.has(clock.getUTCMinutes())) return true
    }
    return false
  }

  /** Whether the clock showed the time of `at` before, and then went back. */
  private isRepeated(at: number, zone: TimeZone): boolean {
    const [now, before] = [zone.offsetAt(at), zone.offsetAt(at - 3 * HOUR)]
    return before > now && zone.offsetAt(at - (before - now)) === before
  }
}
