import { Refusal } from '../../nostr/refusal.ts'
import type { Caller } from '../access/access.ts'
import type { Home } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import type { Answer, Job, State } from './job-book.ts'

type Block = Record<string, unknown>

const DAY = 86_400_000
const LIST = 'jobs'
const ONE = 'job/'
const SETTLES = 10
const PAUSE = 200

const STATES: Record<State, string> = { running: 'Running', waiting: 'Waiting for approval', done: 'Done', failed: 'Failed', rejected: 'Rejected', withdrawn: 'Withdrawn', expired: 'Expired with no answer' }

const quoted = (text: string) => `"${text.replace(/[\\"]/g, '\\$&')}"`
const timeOf = (at: number) => `${new Date(at).toISOString().slice(0, 16).replace('T', ' ')} UTC`
const labelOf = (name: string) => name.charAt(0).toUpperCase() + name.slice(1).replace(/[-_]/g, ' ')

const rowOf = (job: Job): Block => ({ item: job.id, title: job.title, detail: `${STATES[job.state]} · ${job.asker}`, icon: 'hourglass', action: `route push ${ONE}${job.id} --title ${quoted(job.title)}` })

/** Where one caller starts the jobs of a spot, sees them and answers them. */
export class Desk {
  private readonly home: Home
  private readonly caller: Caller
  private readonly spot: Spot

  constructor(home: Home, caller: Caller, spot: Spot) {
    this.home = home
    this.caller = caller
    this.spot = spot
  }

  /**
   * Starts the job `name` with `input`, as the action `action` of the call `call`, and answers its row. The same input again, while that job
   * is open, answers the same job.
   */
  async start(name: string, input: Record<string, unknown>, { title = labelOf(name), action, call }: { title?: string; action: string; call: string }): Promise<Block[]> {
    const { JOBS } = this.home.env
    if (!this.spot.jobs.includes(name)) throw new Error(`${this.spot.id} has no job ${name}.`)
    if (!JOBS) throw new Error('This server has no JOBS. Add the workflow to its wrangler.toml.')
    if (this.caller.name === undefined) throw new Refusal('Only a member can start this.', 403)
    const id = call.replace(/[^\w-]/g, '-')
    const { job, isNew } = await this.book.start({ id, spot: this.spot.id, name, title, action, asker: this.caller.name, input: JSON.stringify(input) })
    if (isNew) {
      try {
        await JOBS.create({ id })
      } catch (error) {
        await this.book.end(id, "It didn't start.")
        throw error
      }
    }
    return [rowOf(await this.settled(job))]
  }

  /** The one row that leads to what waits for an answer, by this caller or by another to their request; none when nothing does. */
  async waiting(): Promise<Block[]> {
    const jobs = (await this.seen()).filter(({ state }) => state === 'waiting')
    if (!jobs.length) return []
    const [first] = jobs
    const action = jobs.length === 1 ? `route push ${ONE}${first.id} --title ${quoted(first.title)}` : `route push ${LIST} --title Waiting`
    return [{ item: LIST, title: `Waiting (${jobs.length})`, detail: jobs.length === 1 ? first.title : undefined, icon: 'hourglass', action }]
  }

  /** What `word` answers on a sheet of the jobs, which `input` names by its route; none when it's no such sheet. */
  async answer(word: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const route = String(input['openspot.route'] ?? '')
    if (route === LIST && word === 'show') return this.list()
    if (!route.startsWith(ONE)) return undefined
    const job = await this.book.find(route.slice(ONE.length))
    if (!job || job.spot !== this.spot.id || !this.sees(job)) throw new Refusal('This request is gone.', 404)
    if (word === 'show') return this.page(job)
    return word === job.approval ? this.judge(job, input) : undefined
  }

  private get book() {
    const { JOB_BOOK } = this.home.env
    if (!JOB_BOOK) throw new Error('This server has no JOB_BOOK. Add the Durable Object to its wrangler.toml.')
    return JOB_BOOK.get(JOB_BOOK.idFromName('jobs'))
  }

  private approves({ approval, asker }: Job): boolean {
    return approval !== undefined && asker !== this.caller.name && this.caller.name !== undefined && this.home.access.approves(this.caller, this.spot.id, approval)
  }

  private sees(job: Job): boolean {
    return (this.caller.name !== undefined && job.asker === this.caller.name) || this.approves(job)
  }

  private async seen(): Promise<Job[]> {
    return (await this.book.list(this.spot.id)).filter((job) => this.sees(job))
  }

  /** The job once it waits or ended, or as it stands after a short while. */
  private async settled(job: Job): Promise<Job> {
    let now = job
    for (let count = 0; now.state === 'running' && count < SETTLES; count++) {
      await new Promise((resolve) => setTimeout(resolve, PAUSE))
      now = (await this.book.find(job.id)) ?? now
    }
    return now
  }

  private async list(): Promise<Block[]> {
    const jobs = await this.seen()
    const waits = jobs.filter(({ state }) => state === 'waiting')
    const recent = jobs.filter(({ state, changed }) => state !== 'waiting' && changed > Date.now() - DAY)
    return [{ frame: '', title: `Waiting (${waits.length})` }, ...[...waits, ...recent].map(rowOf)]
  }

  private page(job: Job): Block[] {
    const { shown, state, due, judge, reason, error, asker, started } = job
    const facts: [string, string | undefined][] = [
      ...Object.entries(JSON.parse(shown ?? '{}')).map(([name, value]): [string, string] => [labelOf(name), String(value)]),
      ['Asked by', asker],
      ['Asked', timeOf(started)],
      ['Expires', state === 'waiting' && due !== undefined ? timeOf(due) : undefined],
      ['Answered by', judge],
      ['Reason', reason],
      ['Why it failed', error],
    ]
    const rows = facts.filter(([, value]) => value !== undefined && value !== '').map(([title, detail], index) => ({ item: `fact-${index}`, parent: 'facts', title, detail, selectable: false }))
    const button = (id: string, title: string, says: Answer['says'], more: Block) => ({ button: id, parent: 'answers', title, action: job.approval, close: false, 'data.answer': says, 'data.round': job.round, ...more })
    const answers = this.approves(job)
      ? [button('approve', 'Approve', 'approve', { class: 'grow bg-accent', shortcut: 'cmd+return' }), button('reject', 'Reject…', 'reject', { class: 'grow', shortcut: 'backspace' })]
      : [button('withdraw', 'Withdraw', 'withdraw', { class: 'grow' })]
    return [
      { frame: '', title: job.title, detail: STATES[state], class: 'gap-inner' },
      { box: 'facts', role: 'list', class: 'grow' }, ...rows,
      ...(state === 'waiting' ? [{ box: 'answers', class: 'flex-row gap-inner px-2' }, ...answers] : []),
    ]
  }

  private async judge(job: Job, input: Record<string, unknown>): Promise<Block[]> {
    const { name } = this.caller
    const { approval = '' } = job
    const reason = typeof input.reason === 'string' ? input.reason.trim() : undefined
    const says = input['openspot.item.data.answer'] ?? (reason === undefined ? undefined : 'reject')
    if (name === undefined || (says !== 'approve' && says !== 'reject' && says !== 'withdraw')) throw new Refusal('This answer is none of approve, reject and withdraw.', 400)
    if (says !== 'withdraw' && !this.approves(job)) throw new Refusal("You can't answer this request.", 403)
    if (says === 'reject' && !reason) return [{ form: approval, title: 'Reject' }, { field: 'reason', title: 'Why', placeholder: `${job.asker} sees this`, required: true }, { button: approval, title: 'Reject' }]
    const answer: Answer = { by: name, says, round: says === 'approve' ? Number(input['openspot.item.data.round']) : job.round, ...(says === 'reject' ? { reason } : {}) }
    const start = Date.now()
    const judged = await this.book.judge(job.id, answer)
    const refused = 'refused' in judged ? judged.refused : undefined
    this.home.log.write({ time: new Date(start).toISOString(), call: job.id, spot: job.spot, action: approval, account: this.caller.account, name, inputs: { answer: says, ...(reason ? { reason } : {}) }, status: refused ? 'refused' : 'done', error: refused, ms: Date.now() - start })
    if ('refused' in judged) throw new Refusal(judged.refused, 409)
    await this.wake(judged.job)
    return this.page(await this.settled(judged.job))
  }

  /** Wakes the workflow of `job` to read its answer. When that fails the answer still stands, and the job reads it at the end of its wait. */
  private async wake({ id, round }: Job): Promise<void> {
    try {
      await (await this.home.env.JOBS?.get(id))?.sendEvent({ type: `answer-${round}`, payload: {} })
    } catch (error) {
      console.error(`The job ${id} didn't wake: ${error instanceof Error ? error.message : String(error)}`)
    }
  }
}
