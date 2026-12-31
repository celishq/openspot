import { DurableObject } from 'cloudflare:workers'
import type { Env } from '../env.ts'
import { HeldCalls } from '../held-calls.ts'
import type { ServerBuild } from '../server-build.ts'
import { SpotServer } from '../spot-server.ts'
import { TimeZone } from '../time-zone.ts'
import { type DueLine, DueLines } from './due-lines.ts'
import { runAsSpot } from './run-as-spot.ts'
import { type Run, RunList } from './run-list.ts'
import { SCHEDULE } from './words.ts'

const TRIES = 3

/** The clock and the last runs of one spot. */
export interface AutomaticRuns extends DurableObject<Env> {
  arm(spot: string, now?: number): Promise<void>
  ring(now?: number): Promise<void>
  runNow(spot: string, cron: string, by: string, time: number, now?: number): Promise<Run | undefined>
  keep(run: Run): Promise<void>
  find(id: string): Promise<Run | undefined>
  last(words: string[], count: number): Promise<Run[]>
  lines(): Promise<DueLine[]>
}

/** The class of the object that rings a spot of `build` at its set times, and keeps its last runs. Each spot has its own, so a slow one holds no other. */
export function automaticRunsClass(build: ServerBuild): new (ctx: DurableObjectState, env: Env) => AutomaticRuns {
  return class extends DurableObject<Env> {
    private readonly runs = new RunList(this.ctx.storage.sql)
    private readonly held = new HeldCalls<Run | undefined>()
    private readonly active = new Set<string>()

    /** Sets the clock for `spot` by its schedule as it is now. A time that passed while the server was away is due at once. */
    async arm(spot: string, now = Date.now()): Promise<void> {
      this.ctx.storage.kv.put('spot', spot)
      this.take(now)
      await this.wind(now)
    }

    override async alarm(): Promise<void> {
      await this.ring()
    }

    /** Runs each line that is due, once however often it was missed, and each run that the server stopped in the middle of. */
    async ring(now = Date.now()): Promise<void> {
      this.take(now)
      for (const line of this.due.pass(now)) this.begin(line, now)
      await Promise.all(this.idle().map((run) => this.start(run)))
      await this.wind(Date.now())
    }

    /** Runs the line `cron` of `spot` now, for the member `by`, and answers the run once it ended, or as it stands after `time` milliseconds; none when it has no such line. */
    async runNow(spot: string, cron: string, by: string, time: number, now = Date.now()): Promise<Run | undefined> {
      await this.arm(spot, now)
      if (!this.due.all().some((line) => line.cron === cron)) return undefined
      const { id } = this.runs.running().find((run) => run.cron === cron) ?? this.begin({ cron, due: now }, now, by)
      const ended = this.held.hold(id, time, undefined)
      await this.wind(now)
      return (await ended) ?? this.runs.find(id)
    }

    /** Keeps `run`, and gives it to each call that waits for its end. */
    async keep(run: Run): Promise<void> {
      this.runs.write(run)
      if (run.state !== 'running') this.held.end(run.id, run)
    }

    async find(id: string): Promise<Run | undefined> {
      return this.runs.find(id)
    }

    /** The last `count` runs of each way to end, of each of `words`, the newest first. */
    async last(words: string[], count: number): Promise<Run[]> {
      return this.runs.last(words, count)
    }

    /** Each line of the schedule, and when it is due. */
    async lines(): Promise<DueLine[]> {
      return this.due.all()
    }

    private get spot(): string {
      return this.ctx.storage.kv.get<string>('spot') ?? ''
    }

    private get due(): DueLines {
      return new DueLines(this.ctx.storage.sql, new TimeZone(build.config.timezone))
    }

    private begin({ cron, due }: DueLine, now: number, by?: string): Run {
      return this.runs.write({ id: crypto.randomUUID(), word: SCHEDULE, state: 'running', started: now, cron, due, by, tries: 0 })
    }

    private async start(run: Run): Promise<void> {
      if (run.tries >= TRIES) return this.keep({ ...run, state: 'failed', ended: Date.now(), error: 'The server stopped each time while this ran.' })
      const { id, cron, due = run.started, by } = run
      const begun = this.runs.write({ ...run, tries: run.tries + 1 })
      this.active.add(id)
      const server = new SpotServer(build, this.env, (work) => this.ctx.waitUntil(work))
      const input = { 'openspot.cron': cron, 'openspot.late': Math.max(0, Math.floor((Date.now() - due) / 1000)) }
      const { state, error } = await runAsSpot(server, server.spots[this.spot], { id, word: SCHEDULE, input, inputs: { cron, ...(by === undefined ? {} : { by }) } }, async () => ({ state: 'done' }))
      this.active.delete(id)
      await this.keep({ ...begun, state, error, ended: Date.now() })
    }

    /** Takes the schedule that the spot has now, and ends what waits to run when it has none any more. */
    private take(now: number): void {
      const lines = build.served[this.spot]?.schedule ?? []
      this.due.take(lines, now)
      if (!lines.length) for (const run of this.idle()) this.runs.write({ ...run, state: 'failed', ended: now, error: 'The spot has no schedule any more.' })
    }

    private async wind(now: number): Promise<void> {
      const next = this.idle().length ? now : this.due.all()[0]?.due
      if (next === undefined) await this.ctx.storage.deleteAlarm()
      else await this.ctx.storage.setAlarm(next)
    }

    /** The runs that nothing works on: new ones, and those that the server stopped in the middle of. */
    private idle(): Run[] {
      return this.runs.running().filter(({ id }) => !this.active.has(id))
    }
  }
}
