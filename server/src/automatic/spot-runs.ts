import type { Caller } from '../access/access.ts'
import type { Env } from '../env.ts'
import type { JobRecord } from '../jobs/job-records.ts'
import { jobRecordsOf } from '../jobs/spot-jobs.ts'
import { Refusal } from '../refusal.ts'
import type { ServerBuild } from '../server-build.ts'
import type { Block } from '../sheets/block.ts'
import { RUN, RUNS, RunSheet, TIME, type WholeRun } from '../sheets/run-sheet.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import type { AutomaticRuns } from './automatic-runs.ts'
import type { DueLine } from './due-lines.ts'
import type { Run } from './run-list.ts'
import { SCHEDULE } from './words.ts'

const SETTLES = 2000
const SHOWN = 20

/** The automatic runs of `spot` on the server that has `env`. */
export function runsOf({ RUNS }: Env, spot: string): DurableObjectStub<AutomaticRuns> {
  if (!RUNS) throw new Error('This server has no RUNS. Run npx openspot-server wrangler, then deploy it again.')
  return RUNS.get(RUNS.idFromName(spot))
}

/** Sets the clock of each spot of `served` that has a schedule. */
export async function armAll({ served }: ServerBuild, env: Env): Promise<void> {
  await Promise.all(Object.entries(served).filter(([, { schedule }]) => schedule?.length).map(([id]) => runsOf(env, id).arm(id)))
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

  /** Whether the caller sees any of them. */
  get isSeen(): boolean {
    return this.words.length > 0
  }

  /** The one row that leads to the runs; none for a caller who sees none. */
  async recent(): Promise<Block[]> {
    if (!this.isSeen) return []
    const [last] = await this.runs.last(this.words, 1)
    return [this.sheet.leading(...(await this.whole(last ? [last] : [])))]
  }

  /** The sheet of the set times and the last runs. */
  async list(): Promise<Block[]> {
    return this.sheet.list(await this.lines(), await this.whole(await this.runs.last(this.words, SHOWN)))
  }

  /** What `word` answers on the sheet of the runs that `route` names; none for a word that it doesn't hear. */
  async answer(word: string, route: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    if (!this.isSeen) throw new Refusal("You can't see the automatic runs of this spot.", 403)
    if (word === 'press' && route.startsWith(TIME)) return this.runNow(String(input['openspot.item.data.cron'] ?? ''))
    if (word !== 'show') return undefined
    if (route.startsWith(TIME)) return this.sheet.time((await this.lines())[Number(route.slice(TIME.length))] ?? gone('time'))
    if (route.startsWith(RUN)) return this.one(await this.runs.find(route.slice(RUN.length)))
    return route === RUNS ? this.list() : gone('sheet')
  }

  private get runs() {
    return runsOf(this.server.env, this.spot.id)
  }

  private get sheet(): RunSheet {
    return new RunSheet(this.server.zone)
  }

  private async one(run: Run | undefined): Promise<Block[]> {
    if (!run || !this.words.includes(run.word)) return gone('run')
    const [whole] = await this.whole([run])
    return this.sheet.one(whole)
  }

  /** The lines of the schedule in the order of its `spot.toml`, for a caller who sees its runs. */
  private async lines(): Promise<DueLine[]> {
    if (!this.words.includes(SCHEDULE)) return []
    const lines = await this.runs.lines()
    return (this.spot.facts.schedule ?? []).flatMap((cron) => lines.filter((line) => line.cron === cron))
  }

  /** `runs`, each with the jobs that it started. */
  private async whole(runs: Run[]): Promise<WholeRun[]> {
    const jobs: JobRecord[] = this.spot.jobs.length && runs.length ? await jobRecordsOf(this.server.env).startedBy(runs.map(({ id }) => id)) : []
    return runs.map((run) => ({ ...run, jobs: jobs.filter((job) => job.run === run.id) }))
  }

  private async runNow(cron: string): Promise<Block[]> {
    if (!this.words.includes(SCHEDULE) || this.caller.name === undefined) throw new Refusal("You can't run this now.", 403)
    return this.one((await this.runs.runNow(this.spot.id, cron, this.caller.name, SETTLES)) ?? gone('time'))
  }
}

function gone(what: string): never {
  throw new Refusal(`This ${what} is gone.`, 404)
}
