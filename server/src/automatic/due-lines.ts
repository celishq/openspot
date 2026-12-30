import type { TimeZone } from '../time-zone.ts'
import { CronLine } from './cron-line.ts'

/** A line of a spot's schedule, and when it is due next. */
export type DueLine = { cron: string; due: number }

/** The lines of the schedule of one spot, by the clock of `zone`, and when each is due. */
export class DueLines {
  private readonly sql: SqlStorage
  private readonly zone: TimeZone

  constructor(sql: SqlStorage, zone: TimeZone) {
    this.sql = sql
    this.zone = zone
    sql.exec('CREATE TABLE IF NOT EXISTS lines (cron TEXT PRIMARY KEY, zone TEXT NOT NULL, due INTEGER NOT NULL)')
  }

  /** Takes `lines` as the schedule: a new one is due from `now` on, and one that stayed keeps its time. */
  take(lines: string[], now: number): void {
    this.sql.exec('DELETE FROM lines WHERE zone != ? OR cron NOT IN (SELECT value FROM json_each(?))', this.zone.name, JSON.stringify(lines))
    for (const cron of lines) this.sql.exec('INSERT OR IGNORE INTO lines (cron, zone, due) VALUES (?, ?, ?)', cron, this.zone.name, this.nextOf(cron, now))
  }

  /** Every line, the next one first. */
  all(): DueLine[] {
    return [...this.sql.exec<DueLine>('SELECT cron, due FROM lines ORDER BY due')]
  }

  /** The lines that are due at `now`, each of which is then due at its next time. */
  pass(now: number): DueLine[] {
    const due = this.all().filter((line) => line.due <= now)
    for (const { cron } of due) this.sql.exec('UPDATE lines SET due = ? WHERE cron = ?', this.nextOf(cron, now), cron)
    return due
  }

  private nextOf(cron: string, after: number): number {
    return new CronLine(cron).next(after, this.zone) ?? Number.MAX_SAFE_INTEGER
  }
}
