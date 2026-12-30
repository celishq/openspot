import type { Access, Caller } from '../access/access.ts'
import { Refusal } from '../refusal.ts'
import type { Answer, JobRecord } from './job-records.ts'

/** What one caller may see of a job, and what they may answer when it waits. */
export class Approval {
  /** Whether the caller asked for the job. */
  readonly isOwn: boolean
  /** Whether the caller may approve or reject it: a role of theirs names its approval, and they didn't ask for it. */
  readonly isTheirs: boolean
  /** Whether the caller may see it as one who sees the automatic runs that started it. */
  private readonly isWatched: boolean
  private readonly job: JobRecord
  private readonly caller: Caller

  constructor(job: JobRecord, caller: Caller, access: Access) {
    this.job = job
    this.caller = caller
    this.isOwn = caller.name !== undefined && job.asker === caller.name
    this.isTheirs = caller.name !== undefined && !this.isOwn && job.approval !== undefined && access.approves(caller, job.spot, job.approval)
    this.isWatched = job.asker === access.spot(job.spot).name && access.watches(caller, job.spot, job.action)
  }

  /** Whether the job waits for the caller, or is theirs. */
  get isPart(): boolean {
    return this.isOwn || this.isTheirs
  }

  /** Whether the caller sees the job at all. */
  get isSeen(): boolean {
    return this.isPart || this.isWatched
  }

  /** The answer that `input` gives, or none for a rejection that has no reason yet; throws a refusal for one that the caller may not give. */
  answerOf(input: Record<string, unknown>): Answer | undefined {
    const { name: by } = this.caller
    const reason = typeof input.reason === 'string' ? input.reason.trim() : undefined
    const says = input['openspot.item.data.answer'] ?? (reason === undefined ? undefined : 'reject')
    if (by === undefined || (says !== 'approve' && says !== 'reject' && says !== 'withdraw')) throw new Refusal('This answer is none of approve, reject and withdraw.', 400)
    if (says === 'withdraw' && !this.isOwn) throw new Refusal(`Only ${this.job.asker} can withdraw this request.`, 409)
    if (says !== 'withdraw' && !this.isTheirs) throw new Refusal(this.isOwn ? "You can't answer your own request." : "You can't answer this request.", 403)
    if (says === 'approve') return { by, says, round: Number(input['openspot.item.data.round']) }
    if (says === 'withdraw') return { by, says, round: this.job.round }
    return reason ? { by, says, round: this.job.round, reason } : undefined
  }
}
