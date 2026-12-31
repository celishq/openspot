import type { Caller } from '../access/access.ts'
import { SpotRuns } from '../automatic/spot-runs.ts'
import { SpotJobs } from '../jobs/spot-jobs.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import type { Block } from './block.ts'
import { LIST, listOf, ONE } from './job-sheet.ts'
import { RUNS } from './run-sheet.ts'

/** The sheets of a spot that the server draws itself for one caller: those of its jobs and of its automatic runs. */
export class ServerSheets {
  private readonly spot: Spot
  private readonly jobs: SpotJobs
  private readonly runs: SpotRuns
  /** Whether the caller is a member who may not run the spot's own first sheet. */
  private readonly isShutOut: boolean
  /** Whether the spot has a first sheet of its own for the caller. */
  private readonly isShown: boolean

  constructor(server: SpotServer, caller: Caller, spot: Spot) {
    const isAllowed = server.access.allows(caller, spot.id, { action: 'show' })
    this.spot = spot
    this.jobs = new SpotJobs(server, caller, spot)
    this.runs = new SpotRuns(server, caller, spot)
    this.isShutOut = caller.name !== undefined && !isAllowed
    this.isShown = isAllowed && spot.runs('show')
  }

  /** What `word` answers on the sheet that `input` names by its route; none when that is a sheet of the spot. */
  async answer(word: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const route = String(input['openspot.route'] ?? '')
    if (route === '') return word === 'show' ? this.first() : undefined
    if (this.spot.jobs.length && route === LIST) return word === 'show' ? this.listed() : undefined
    if (this.spot.jobs.length && route.startsWith(ONE)) return this.jobs.answer(word, route.slice(ONE.length), input)
    if (this.spot.automatic.length && (route === RUNS || route.startsWith(`${RUNS}/`))) return this.runs.answer(word, route, input)
    return undefined
  }

  /** The first sheet, for a caller to whom the spot shows none of its own: their jobs, then the way to the runs, or the runs themselves when they have no job. */
  private async first(): Promise<Block[] | undefined> {
    const hasRuns = this.runs.isSeen && !this.isShown
    if (!this.spot.jobs.length || !this.isShutOut) return hasRuns ? this.runs.list() : undefined
    const jobs = await this.jobs.seen()
    if (hasRuns && !jobs.waiting.length && !jobs.recent.length) return this.runs.list()
    return [...listOf(jobs), ...(await this.runs.recent())]
  }

  private async listed(): Promise<Block[]> {
    return listOf(await this.jobs.seen())
  }
}
