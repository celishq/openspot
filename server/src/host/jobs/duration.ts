const UNITS: Record<string, number> = { second: 1000, minute: 60_000, hour: 3_600_000, day: 86_400_000 }

/** The milliseconds of a time such as `24 hours`; throws for one that isn't a whole number of seconds, minutes, hours or days. */
export function millisecondsOf(text: string): number {
  const [, count, unit] = /^(\d+) (second|minute|hour|day)s?$/.exec(text) ?? []
  if (!unit || count === '0') throw new Error(`A time is like "24 hours", and got ${text}.`)
  return Number(count) * UNITS[unit]
}
