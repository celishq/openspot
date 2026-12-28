const UNITS: Record<string, number> = { s: 1, m: 60, h: 3600, d: 86_400 }

/** The seconds of a time such as `90s`, `10m`, `2h` or `7d`, or none for another text. */
export function secondsOf(time: string): number | undefined {
  const [, count, unit] = /^([1-9]\d{0,6})([smhd])$/.exec(time) ?? []
  return count === undefined ? undefined : Number(count) * UNITS[unit]
}
