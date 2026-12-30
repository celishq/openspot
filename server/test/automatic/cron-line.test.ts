import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { CronLine } from '../../src/automatic/cron-line.ts'
import { TimeZone } from '../../src/automatic/time-zone.ts'

type Case = { line: string; isCron?: false; after: string; next: string | null }
const cases: Case[] = JSON.parse(readFileSync(new URL('fixture/cron.json', import.meta.url), 'utf8'))

const nexts = (line: string, zone: string, after: string, count: number) => {
  const [cron, at] = [new CronLine(line), new TimeZone(zone)]
  const found: string[] = []
  for (let time = Date.parse(after); found.length < count; found.push(new Date(time).toISOString().slice(0, 16))) time = cron.next(time, at) ?? Number.NaN
  return found
}

describe('a line of cron', () => {
  it('is due when it is due on the Mac', () => {
    const utc = new TimeZone('UTC')
    for (const { line, isCron, after, next } of cases) {
      if (isCron === false) expect(() => new CronLine(line), line).toThrow('is no line of cron')
      else expect(new CronLine(line).next(Date.parse(after), utc) ?? null, line).toBe(next && Date.parse(next))
    }
  })

  it('is due by the clock of its time zone, in winter and in summer', () => {
    expect(nexts('0 2 * * *', 'Europe/Berlin', '2026-01-10T12:00Z', 1)).toEqual(['2026-01-11T01:00'])
    expect(nexts('0 2 * * *', 'Europe/Berlin', '2026-07-10T12:00Z', 1)).toEqual(['2026-07-11T00:00'])
    expect(nexts('0 0 1 1 *', 'Asia/Kolkata', '2026-07-10T12:00Z', 1)).toEqual(['2026-12-31T18:30'])
  })

  it('is due right after a time that the clock goes forward over', () => {
    expect(nexts('30 2 * * *', 'Europe/Berlin', '2026-03-28T12:00Z', 2)).toEqual(['2026-03-29T01:00', '2026-03-30T00:30'])
  })

  it('is due once when the clock goes back over its hour, and each time when it is due in every hour', () => {
    expect(nexts('30 2 * * *', 'Europe/Berlin', '2026-10-24T12:00Z', 2)).toEqual(['2026-10-25T00:30', '2026-10-26T01:30'])
    expect(nexts('0 * * * *', 'Europe/Berlin', '2026-10-24T23:30Z', 3)).toEqual(['2026-10-25T00:00', '2026-10-25T01:00', '2026-10-25T02:00'])
  })
})
