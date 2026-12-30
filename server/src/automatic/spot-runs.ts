import type { Caller } from '../access/access.ts'
import type { Env } from '../env.ts'
import type { Block } from '../jobs/job-sheet.ts'
import { jobRecordsOf } from '../jobs/spot-jobs.ts'
import { Refusal } from '../refusal.ts'
import type { ServerBuild } from '../server-build.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import type { AutomaticRuns } from './automatic-runs.ts'
import { RUN, RUNS, RunSheet, TIME, type WholeRun } from './run-sheet.ts'
import { TimeZone } from './time-zone.ts'
import { SCHEDULE } from './words.ts'

const SETTLES = 2000
const SHOWN = 50

/** One run of a spot that no person called: the word it heard, when, and how it ended. Times are in milliseconds. */
export type Run = {
  id: string
  word: string
  state: 'running' | 'done' | 'refused' | 'failed'
  started: number
  ended?: number
  /** The line that it ran for, and when that was due. */
  cron?: string
  due?: number
  /** The member who pressed Run Now. */
  by?: string
  error?: string
  /** How often it was started: more than once when the server stopped while it ran. */
  tries: number
}

/** A line of a spot's schedule, and when it is due next. */
export type DueLine = { cron: string; due: number }

/** The automatic runs of `spot` on the server that has `env`. */
export function automaticRunsIn({ RUNS }: Env, spot: string): DurableObjectStub<AutomaticRuns> {
  if (!RUNS) throw new Error('This server has no RUNS. Add the Durable Object to its wrangler.toml.')
  return RUNS.get(RUNS.idFromName(spot))
}

/** Sets the clock of each spot of `served` that has a schedule. */
export async function armAll({ served }: ServerBuild, env: Env): Promise<void> {
  await Promise.all(Object.entries(served).filter(([, { schedule }]) => schedule?.length).map(([id]) => automaticRunsIn(env, id).arm(id)))
}

/** The automatic runs of a spot, as one caller sees them and runs one now. A caller sees the runs of each word that a role of theirs names. */
export class SpotRuns {
  private readonly server: SpotServer
  private readonly caller: Caller
  private readonly spot: Spot
  private readonly words: string[]

  constructor(server: SpotServer, caller: Caller, spot: Spot) {
    this.server = server
    this.caller = caller
    this.spot = spot
    this.words = spot.automatic.filter((word) => server.access.watches(caller, spot.id, word))
  }

  /** The one row that leads to the runs; none for a caller who sees none. */
  async recent(): Promise<Block[]> {
    return this.words.length ? [this.sheet.leading((await this.read()).runs)] : []
  }

  /** What `word` answers on a sheet of the runs, which `input` names by its route, or on the first sheet of a spot that shows this caller nothing; none when it's no such sheet. */
  async answer(word: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const route = String(input['openspot.route'] ?? '')
    const isFirst = route === '' && this.words.length > 0 && !this.isShown
    if (!this.spot.automatic.length || (route !== RUNS && !route.startsWith(RUN) && !route.startsWith(TIME) && !isFirst)) return undefined
    if (!this.words.length) throw new Refusal("You can't see the automatic runs of this spot.", 403)
    if (word === 'press' && route.startsWith(TIME)) return this.runNow(String(input['openspot.item.data.cron'] ?? ''))
    if (word !== 'show') return undefined
    const { lines, runs } = await this.read()
    if (route.startsWith(TIME)) return this.sheet.time(lines[Number(route.slice(TIME.length))] ?? gone('time'))
    if (route.startsWith(RUN)) return this.sheet.one(runs.find(({ id }) => id === route.slice(RUN.length)) ?? gone('run'))
    return this.sheet.list(lines, runs.slice(0, SHOWN))
  }

  private get sheet(): RunSheet {
    const zone = this.server.config.timezone ?? 'UTC'
    return new RunSheet(new TimeZone(zone), zone)
  }

  /** Whether the spot has a first sheet of its own for the caller. */
  private get isShown(): boolean {
    return this.spot.runs('show') && this.server.access.allows(this.caller, this.spot.id, { action: 'show' })
  }

  private async read(): Promise<{ lines: DueLine[]; runs: WholeRun[] }> {
    const { lines, runs } = await automaticRunsIn(this.server.env, this.spot.id).list()
    const jobs = this.spot.jobs.length ? await jobRecordsOf(this.server.env).list(this.spot.id) : []
    return {
      lines: this.words.includes(SCHEDULE) ? (this.spot.facts.schedule ?? []).flatMap((cron) => lines.filter((line) => line.cron === cron)) : [],
      runs: runs.filter(({ word }) => this.words.includes(word)).map((run) => ({ ...run, jobs: jobs.filter((job) => job.run === run.id) })),
    }
  }

  private async runNow(cron: string): Promise<Block[]> {
    if (!this.words.includes(SCHEDULE) || this.caller.name === undefined) throw new Refusal("You can't run this now.", 403)
    const run = (await automaticRunsIn(this.server.env, this.spot.id).runNow(this.spot.id, cron, this.caller.name, SETTLES)) ?? gone('time')
    return this.sheet.one((await this.read()).runs.find(({ id }) => id === run.id) ?? { ...run, jobs: [] })
  }
}

function gone(what: string): never {
  throw new Refusal(`This ${what} is gone.`, 404)
}
