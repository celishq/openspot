import { sha256 } from '@noble/hashes/sha2.js'
import { bytesToHex, utf8ToBytes } from '@noble/hashes/utils.js'
import type { Caller } from '../access/access.ts'
import type { Reach } from '../access/reach.ts'
import type { Env } from '../env.ts'
import { Refusal } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import { Approval } from './approval.ts'
import type { JobRecord, JobRecords } from './job-records.ts'
import { type Block, LIST, listOf, ONE, reasonOf, rowOf, sheetOf, titleOf, waitingRow } from './job-sheet.ts'

const DAY = 86_400_000
const SETTLES = 2000

/** The record of every job of the server that has `env`. */
export function jobRecordsOf({ JOB_RECORDS }: Env): DurableObjectStub<JobRecords> {
  if (!JOB_RECORDS) throw new Error('This server has no JOB_RECORDS. Add the Durable Object to its wrangler.toml.')
  return JOB_RECORDS.get(JOB_RECORDS.idFromName('jobs'))
}

/** The jobs of a spot, as one caller starts them, sees them and answers them. */
export class SpotJobs {
  private readonly server: SpotServer
  private readonly caller: Caller
  private readonly spot: Spot

  constructor(server: SpotServer, caller: Caller, spot: Spot) {
    this.server = server
    this.caller = caller
    this.spot = spot
  }

  /**
   * Starts the job `name` with `input`, from the action that `reach` names, and answers its row. The same input again, while that job is
   * open, answers the same job. With `once`, such as the id of an event, each start with the same one answers the same job, also after it ended.
   */
  async start(name: string, input: Record<string, unknown>, { call, action, through }: Reach, { title = titleOf(name), once, run }: { title?: string; once?: string; run?: string } = {}): Promise<Block[]> {
    const { JOBS } = this.server.env
    if (!this.spot.jobs.includes(name)) throw new Error(`${this.spot.id} has no job ${name}.`)
    if (!JOBS) throw new Error('This server has no JOBS. Add the workflow to its wrangler.toml.')
    if (this.caller.name === undefined) throw new Refusal('Only a member can start this.', 403)
    if (once !== undefined && (typeof once !== 'string' || !once)) throw new Error('once takes a text, such as the id of an event.')
    const id = once === undefined ? call.replace(/[^\w-]/g, '-') : `once-${bytesToHex(sha256(utf8ToBytes(JSON.stringify([this.spot.id, name, once]))))}`
    const { job, isNew } = await this.records.start({ id, spot: this.spot.id, name, title, action, through, asker: this.caller.name, run, input: JSON.stringify(input) }, once !== undefined)
    if (isNew || (job.state === 'running' && !(await this.isAtWork(JOBS, job)))) await this.create(JOBS, job, isNew)
    return [rowOf(await this.settled(job))]
  }

  /** Whether the workflow of `job` is there. It isn't when the server stopped between the record and the workflow. */
  private async isAtWork(jobs: Workflow, { id }: JobRecord): Promise<boolean> {
    try {
      await jobs.get(id)
      return true
    } catch {
      return false
    }
  }

  /** Starts the workflow of `job`; when that fails, a new one is forgotten, so the next start tries again. */
  private async create(jobs: Workflow, job: JobRecord, isNew: boolean): Promise<void> {
    try {
      await jobs.create({ id: job.id })
    } catch (error) {
      if (await this.isAtWork(jobs, job)) return
      if (isNew) await this.records.forget(job.id)
      throw error
    }
  }

  /** The one row that leads to what waits for an answer, by this caller or by another to their request; none when nothing does. */
  async waiting(): Promise<Block[]> {
    return waitingRow((await this.seen()).filter(({ state }) => state === 'waiting'))
  }

  /** What `word` answers on a sheet of the jobs, which `input` names by its route, or on the first sheet for a member who may not run `show`; none when it's no such sheet. */
  async answer(word: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const route = String(input['openspot.route'] ?? '')
    if (word === 'show' && (route === LIST || (route === '' && this.isApproverOnly))) return this.list()
    if (!route.startsWith(ONE)) return undefined
    const job = await this.records.find(route.slice(ONE.length))
    const approval = job?.spot === this.spot.id ? this.approvalOf(job) : undefined
    if (!job || !approval?.isSeen) throw new Refusal('This request is gone.', 404)
    if (word === 'show') return sheetOf(job, approval)
    return word === job.approval ? this.judge(job, approval, input) : undefined
  }

  private get isApproverOnly(): boolean {
    return this.caller.name !== undefined && !this.server.access.allows(this.caller, this.spot.id, { action: 'show' })
  }

  private get records() {
    return jobRecordsOf(this.server.env)
  }

  private approvalOf(job: JobRecord): Approval {
    return new Approval(job, this.caller, this.server.access)
  }

  private async seen(): Promise<JobRecord[]> {
    return (await this.records.list(this.spot.id)).filter((job) => this.approvalOf(job).isPart)
  }

  /** The job once it waits or ended, or as it stands after a short while. */
  private async settled(job: JobRecord): Promise<JobRecord> {
    return (await this.records.settled(job.id, SETTLES)) ?? job
  }

  private async list(): Promise<Block[]> {
    const jobs = await this.seen()
    const waits = jobs.filter(({ state }) => state === 'waiting')
    const recent = jobs.filter(({ state, changed }) => state !== 'waiting' && changed > Date.now() - DAY)
    return listOf(waits, recent)
  }

  private async judge(job: JobRecord, approval: Approval, input: Record<string, unknown>): Promise<Block[]> {
    const answer = approval.answerOf(input)
    if (!answer) return reasonOf(job)
    const { by: name, says, reason } = answer
    const start = Date.now()
    const judged = await this.records.judge(job.id, answer)
    const refused = 'error' in judged ? judged.error : undefined
    this.server.log.write(start, { call: job.id, spot: job.spot, action: job.approval ?? '', account: this.caller.account, name, inputs: { answer: says, ...(reason ? { reason } : {}) } }, refused ? 'refused' : 'done', refused)
    if ('error' in judged) throw new Refusal(judged.error, judged.status)
    await this.wake(judged.job)
    const now = await this.settled(judged.job)
    return sheetOf(now, this.approvalOf(now))
  }

  /** Wakes the workflow of `job` to read its answer. When that fails the answer still stands, and the job reads it at the end of its wait. */
  private async wake({ id, round }: JobRecord): Promise<void> {
    try {
      await (await this.server.env.JOBS?.get(id))?.sendEvent({ type: `answer-${round}`, payload: {} })
    } catch (error) {
      console.error(`The job ${id} didn't wake: ${error instanceof Error ? error.message : String(error)}`)
    }
  }
}
