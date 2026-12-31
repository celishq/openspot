import { sha256 } from '@noble/hashes/sha2.js'
import { bytesToHex, utf8ToBytes } from '@noble/hashes/utils.js'
import type { Caller } from '../access/access.ts'
import type { Reach } from '../access/reach.ts'
import type { Env } from '../env.ts'
import { Refusal } from '../refusal.ts'
import { type Block, titleOf } from '../sheets/block.ts'
import { reasonOf, rowOf, sheetOf, waitingRow } from '../sheets/job-sheet.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import { Approval } from './approval.ts'
import type { JobRecord, JobRecords } from './job-records.ts'

const DAY = 86_400_000
const SETTLES = 2000

/** The record of every job of the server that has `env`. */
export function jobRecordsOf({ JOB_RECORDS }: Env): DurableObjectStub<JobRecords> {
  if (!JOB_RECORDS) throw new Error('This server has no JOB_RECORDS. Run npx openspot-server wrangler, then deploy it again.')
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
    if (!JOBS) throw new Error('This server has no JOBS. Run npx openspot-server wrangler, then deploy it again.')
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
    return waitingRow(this.partOf(await this.records.waiting(this.spot.id)))
  }

  /** The jobs that wait for the caller or are theirs: those that wait, and the others of the last day. */
  async seen(): Promise<{ waiting: JobRecord[]; recent: JobRecord[] }> {
    const { id } = this.spot
    const [waiting, recent] = await Promise.all([this.records.waiting(id), this.records.recent(id, this.caller.name ?? '', Date.now() - DAY)])
    return { waiting: this.partOf(waiting), recent: this.partOf(recent) }
  }

  /** What `word` answers on the sheet of the job `id`; none for a word that it doesn't hear. */
  async answer(word: string, id: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const job = await this.records.find(id)
    const approval = job?.spot === this.spot.id ? this.approvalOf(job) : undefined
    if (!job || !approval?.isSeen) throw new Refusal('This request is gone.', 404)
    if (word === 'show') return sheetOf(job, approval, this.server.zone)
    return word === job.approval ? this.judge(job, approval, input) : undefined
  }

  private get records() {
    return jobRecordsOf(this.server.env)
  }

  private approvalOf(job: JobRecord): Approval {
    return new Approval(job, this.caller, this.server.access)
  }

  private partOf(jobs: JobRecord[]): JobRecord[] {
    return jobs.filter((job) => this.approvalOf(job).isPart)
  }

  /** The job once it waits or ended, or as it stands after a short while. */
  private async settled(job: JobRecord): Promise<JobRecord> {
    return (await this.records.settled(job.id, SETTLES)) ?? job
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
    return sheetOf(now, this.approvalOf(now), this.server.zone)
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
