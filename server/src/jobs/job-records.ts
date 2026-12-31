import { DurableObject } from 'cloudflare:workers'
import type { Reach } from '../access/reach.ts'
import type { Env } from '../env.ts'
import { HeldCalls } from '../held-calls.ts'
import type { Refused } from '../refusal.ts'

/** Where a job stands: at work, waiting for a person, or ended in one of five ways. */
export type State = 'running' | 'waiting' | 'done' | 'failed' | 'rejected' | 'withdrawn' | 'expired'

/** One job: what a member started, what it asks another to approve, and how that ended. Times are in milliseconds. */
export type JobRecord = Omit<Reach, 'call'> & {
  id: string
  spot: string
  name: string
  title: string
  asker: string
  /** The automatic run that started it. */
  run?: string
  input: string
  state: State
  started: number
  changed: number
  approval?: string
  round: number
  shown?: string
  due?: number
  judge?: string
  reason?: string
  error?: string
}

/** What a person answers to a job that waits. */
export type Answer = { by: string; says: 'approve' | 'reject' | 'withdraw'; round: number; reason?: string }

const STATE = "json_extract(job, '$.state')"
const RUN = "json_extract(job, '$.run')"
const ENDED = 30 * 24 * 60 * 60_000
const refusal = (error: string): Refused => ({ status: 409, error })
const isOpen = ({ state }: JobRecord) => state === 'running' || state === 'waiting'

/** Every job of a server, in one object, so two answers to one job can't both count. */
export class JobRecords extends DurableObject<Env> {
  private readonly held = new HeldCalls<JobRecord | undefined>()

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env)
    ctx.storage.sql.exec('CREATE TABLE IF NOT EXISTS jobs (id TEXT PRIMARY KEY, spot TEXT NOT NULL, changed INTEGER NOT NULL, job TEXT NOT NULL)')
    ctx.storage.sql.exec('CREATE INDEX IF NOT EXISTS jobs_by_change ON jobs (changed)')
    ctx.storage.sql.exec(`CREATE INDEX IF NOT EXISTS jobs_by_state ON jobs (spot, ${STATE}, changed)`)
    ctx.storage.sql.exec(`CREATE INDEX IF NOT EXISTS jobs_by_run ON jobs (${RUN}) WHERE ${RUN} IS NOT NULL`)
  }

  /** Keeps a new job, and answers it; the one of the same id instead, or, unless the job `isOnce`, the one that the same member has open for the same input. */
  async start(given: Pick<JobRecord, 'id' | 'spot' | 'name' | 'title' | 'action' | 'through' | 'asker' | 'run' | 'input'>, isOnce = false, now = Date.now()): Promise<{ job: JobRecord; isNew: boolean }> {
    this.ctx.storage.sql.exec(`DELETE FROM jobs WHERE changed < ? AND ${STATE} NOT IN ('running', 'waiting')`, now - ENDED)
    const same = this.read(given.id) ?? (isOnce ? [] : this.all(`spot = ? AND ${STATE} IN ('running', 'waiting')`, given.spot)).find((job) => job.name === given.name && job.asker === given.asker && job.input === given.input)
    if (same) return { job: same, isNew: false }
    return { job: this.write({ ...given, state: 'running', started: now, changed: now, round: 0 }), isNew: true }
  }

  /** Forgets the job `id`, which never started. */
  async forget(id: string): Promise<void> {
    this.ctx.storage.sql.exec('DELETE FROM jobs WHERE id = ?', id)
  }

  /** The job `id`, if there is one. */
  async find(id: string): Promise<JobRecord | undefined> {
    return this.read(id)
  }

  /** The job `id` once it waits or ended, or as it stands after `time` milliseconds. */
  async settled(id: string, time: number): Promise<JobRecord | undefined> {
    const job = this.read(id)
    if (job?.state !== 'running') return job
    return (await this.held.hold(id, time, undefined)) ?? this.read(id)
  }

  /** The jobs of `spot` that wait for a person, the newest first. */
  async waiting(spot: string): Promise<JobRecord[]> {
    return this.all(`spot = ? AND ${STATE} = 'waiting'`, spot)
  }

  /** The jobs of `spot` that don't wait and changed after `since`, the newest first: those of `asker`, and those that asked a person to approve. */
  async recent(spot: string, asker: string, since: number): Promise<JobRecord[]> {
    return this.all(`spot = ? AND changed > ? AND ${STATE} != 'waiting' AND (json_extract(job, '$.asker') = ? OR json_extract(job, '$.approval') IS NOT NULL)`, spot, since, asker)
  }

  /** The jobs that the automatic runs `runs` started, the newest first. */
  async startedBy(runs: string[]): Promise<JobRecord[]> {
    return this.all(`${RUN} IN (SELECT value FROM json_each(?))`, JSON.stringify(runs))
  }

  /** Has the job `id` wait until `due` for one who may run `approval`, who sees `shown`. */
  async wait(id: string, { approval, shown, due }: { approval: string; shown: string; due: number }): Promise<JobRecord | undefined> {
    const job = this.read(id)
    return job && this.write({ ...job, state: 'waiting', approval, shown, due, round: job.round + 1, judge: undefined, reason: undefined, changed: Date.now() })
  }

  /** Takes to the job `id`, once, an answer that its `Approval` lets a person give; or says why it comes too late. */
  async judge(id: string, { by, says, round, reason }: Answer, now = Date.now()): Promise<{ job: JobRecord } | Refused> {
    const job = this.read(id)
    if (!job) return refusal('This request is gone.')
    if (job.state !== 'waiting') return refusal(job.judge ? `${job.judge} answered this request already.` : 'This request waits for no answer.')
    if (job.round !== round) return refusal('This request changed. Look at it again.')
    if (job.due !== undefined && now >= job.due) return refusal('This request expired.')
    const state = { approve: 'running', reject: 'rejected', withdraw: 'withdrawn' } as const
    return { job: this.write({ ...job, state: state[says], judge: by, reason, changed: now }) }
  }

  /** Ends the wait of the job `id` when its time is over and nobody answered, and says where the job stands. */
  async lapse(id: string, round: number): Promise<JobRecord | undefined> {
    const job = this.read(id)
    return job?.state === 'waiting' && job.round === round ? this.write({ ...job, state: 'expired', changed: Date.now() }) : job
  }

  /** Ends the job `id` as done, or as failed with `error`; one that ended already stays as it is. */
  async end(id: string, error?: string): Promise<JobRecord | undefined> {
    const job = this.read(id)
    return job && isOpen(job) ? this.write({ ...job, state: error === undefined ? 'done' : 'failed', error, changed: Date.now() }) : job
  }

  private read(id: string): JobRecord | undefined {
    const [row] = this.ctx.storage.sql.exec<{ job: string }>('SELECT job FROM jobs WHERE id = ?', id)
    return row && JSON.parse(row.job)
  }

  private all(where: string, ...values: (string | number)[]): JobRecord[] {
    return [...this.ctx.storage.sql.exec<{ job: string }>(`SELECT job FROM jobs WHERE ${where} ORDER BY changed DESC`, ...values)].map(({ job }) => JSON.parse(job))
  }

  private write(job: JobRecord): JobRecord {
    this.ctx.storage.sql.exec('INSERT OR REPLACE INTO jobs (id, spot, changed, job) VALUES (?, ?, ?, ?)', job.id, job.spot, job.changed, JSON.stringify(job))
    if (job.state !== 'running') this.held.end(job.id, job)
    return job
  }
}
