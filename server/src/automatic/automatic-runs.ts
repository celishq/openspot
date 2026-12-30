import { DurableObject } from 'cloudflare:workers'
import type { Env } from '../env.ts'
import { HeldCalls } from '../held-calls.ts'
import type { ServerBuild } from '../server-build.ts'
import { SpotServer } from '../spot-server.ts'
import { automaticRun } from './automatic-run.ts'
import { CronLine } from './cron-line.ts'
import type { DueLine, Run } from './spot-runs.ts'
import { TimeZone } from './time-zone.ts'
import { SCHEDULE } from './words.ts'

const TRIES = 3
const KEPT = 100

/** The clock and the last runs of one spot. */
export interface AutomaticRuns extends DurableObject<Env> {
  arm(spot: string, now?: number): Promise<void>
  ring(now?: number): Promise<void>
  runNow(spot: string, cron: string, by: string, time: number, now?: number): Promise<Run | undefined>
  keep(run: Run): Promise<void>
  list(): Promise<{ runs: Run[]; lines: DueLine[] }>
}

/** The object that rings a spot of `build` at its set times, and keeps its last runs. Each spot has its own, so a slow one holds no other. */
export function automaticRunsOf(build: ServerBuild): new (ctx: DurableObjectState, env: Env) => AutomaticRuns {
  return class extends DurableObject<Env> {
    private readonly held = new HeldCalls<Run | undefined>()
    private readonly active = new Set<string>()

    constructor(ctx: DurableObjectState, env: Env) {
      super(ctx, env)
      ctx.storage.sql.exec('CREATE TABLE IF NOT EXISTS lines (cron TEXT PRIMARY KEY, zone TEXT NOT NULL, due INTEGER NOT NULL)')
      ctx.storage.sql.exec('CREATE TABLE IF NOT EXISTS runs (id TEXT PRIMARY KEY, word TEXT NOT NULL, started INTEGER NOT NULL, run TEXT NOT NULL)')
    }

    /** Sets the clock for `spot` by its schedule as it is now. A time that passed while the server was away is due at once. */
    async arm(spot: string, now = Date.now()): Promise<void> {
      this.ctx.storage.kv.put('spot', spot)
      this.read(now)
      await this.wind(now)
    }

    override async alarm(): Promise<void> {
      await this.ring()
    }

    /** Runs each line that is due, once however often it was missed, and each run that the server stopped in the middle of. */
    async ring(now = Date.now()): Promise<void> {
      this.read(now)
      for (const { cron, due } of this.dueLines().filter((line) => line.due <= now)) {
        this.write({ id: crypto.randomUUID(), word: SCHEDULE, state: 'running', started: now, cron, due, tries: 0 })
        this.ctx.storage.sql.exec('UPDATE lines SET due = ? WHERE cron = ?', this.nextOf(cron, now), cron)
      }
      await Promise.all(this.waiting().map((run) => this.start(run)))
      await this.wind(Date.now())
    }

    /** Runs the line `cron` of `spot` now, for the member `by`, and answers the run once it ended, or as it stands after `time` milliseconds; none when it has no such line. */
    async runNow(spot: string, cron: string, by: string, time: number, now = Date.now()): Promise<Run | undefined> {
      await this.arm(spot, now)
      if (!this.dueLines().some((line) => line.cron === cron)) return undefined
      const open = this.all().find((run) => run.state === 'running' && run.cron === cron)
      const run = open ?? this.write({ id: crypto.randomUUID(), word: SCHEDULE, state: 'running', started: now, cron, due: now, by, tries: 0 })
      const ended = this.held.hold(run.id, time, undefined)
      await this.wind(now)
      return (await ended) ?? this.find(run.id)
    }

    /** Keeps `run`, which ended elsewhere. */
    async keep(run: Run): Promise<void> {
      this.write(run)
    }

    /** The last runs, the newest first, and when each line is due. */
    async list(): Promise<{ runs: Run[]; lines: DueLine[] }> {
      return { runs: this.all(), lines: this.dueLines() }
    }

    private async start(run: Run): Promise<void> {
      if (run.tries >= TRIES) {
        this.write({ ...run, state: 'failed', ended: Date.now(), error: 'The server stopped each time while this ran.' })
        return
      }
      const { id, cron, due = run.started, by } = run
      this.active.add(id)
      this.write({ ...run, tries: run.tries + 1 })
      const server = new SpotServer(build, this.env, (work) => this.ctx.waitUntil(work))
      const input = { 'openspot.cron': cron, 'openspot.late': Math.max(0, Math.floor((Date.now() - due) / 1000)) }
      const { state, error } = await automaticRun(server, server.spots[this.spot], { id, word: SCHEDULE, input, inputs: { cron, ...(by === undefined ? {} : { by }) } }, async () => ({ state: 'done' }))
      this.active.delete(id)
      this.write({ ...run, tries: run.tries + 1, state, error, ended: Date.now() })
    }

    private get spot(): string {
      return this.ctx.storage.kv.get<string>('spot') ?? ''
    }

    private get zone(): string {
      return build.config.timezone ?? 'UTC'
    }

    private nextOf(cron: string, after: number): number {
      return new CronLine(cron).next(after, new TimeZone(this.zone)) ?? Number.MAX_SAFE_INTEGER
    }

    /** Takes the lines that the spot has now: a new one is due from `now` on, and one that stayed keeps its time. */
    private read(now: number): void {
      const { sql } = this.ctx.storage
      const lines = build.served[this.spot]?.schedule ?? []
      const known = [...sql.exec<{ cron: string; zone: string }>('SELECT cron, zone FROM lines')]
      const kept = known.filter(({ cron, zone }) => zone === this.zone && lines.includes(cron)).map(({ cron }) => cron)
      for (const { cron } of known) if (!kept.includes(cron)) sql.exec('DELETE FROM lines WHERE cron = ?', cron)
      for (const cron of lines) if (!kept.includes(cron)) sql.exec('INSERT OR IGNORE INTO lines (cron, zone, due) VALUES (?, ?, ?)', cron, this.zone, this.nextOf(cron, now))
      if (!lines.length) for (const run of this.waiting()) this.write({ ...run, state: 'failed', ended: now, error: 'The spot has no schedule any more.' })
    }

    private async wind(now: number): Promise<void> {
      const next = this.waiting().length ? now : Math.min(...this.dueLines().map(({ due }) => due))
      if (Number.isFinite(next)) await this.ctx.storage.setAlarm(next)
      else await this.ctx.storage.deleteAlarm()
    }

    private dueLines(): DueLine[] {
      return [...this.ctx.storage.sql.exec<DueLine>('SELECT cron, due FROM lines ORDER BY due')]
    }

    /** The runs that nothing works on: new ones, and those that the server stopped in the middle of. */
    private waiting(): Run[] {
      return this.all().filter(({ id, state }) => state === 'running' && !this.active.has(id))
    }

    private all(): Run[] {
      return [...this.ctx.storage.sql.exec<{ run: string }>('SELECT run FROM runs ORDER BY started DESC, rowid DESC')].map(({ run }) => JSON.parse(run))
    }

    private find(id: string): Run | undefined {
      return this.all().find((run) => run.id === id)
    }

    private write(run: Run): Run {
      const { sql } = this.ctx.storage
      sql.exec('INSERT INTO runs (id, word, started, run) VALUES (?, ?, ?, ?) ON CONFLICT (id) DO UPDATE SET run = excluded.run', run.id, run.word, run.started, JSON.stringify(run))
      sql.exec("DELETE FROM runs WHERE word = ? AND json_extract(run, '$.state') != 'running' AND id NOT IN (SELECT id FROM runs WHERE word = ? ORDER BY started DESC, rowid DESC LIMIT ?)", run.word, run.word, KEPT)
      if (run.state !== 'running') this.held.end(run.id, run)
      return run
    }
  }
}
