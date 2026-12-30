import type { Approval } from './approval.ts'
import type { Answer, JobRecord, State } from './job-records.ts'

export type Block = Record<string, unknown>

/** The route of the sheet that lists the jobs of a spot, and the start of the route of one job. */
export const LIST = 'jobs'
export const ONE = 'job/'

const STATES: Record<State, string> = { running: 'Running', waiting: 'Waiting for approval', done: 'Done', failed: 'Failed', rejected: 'Rejected', withdrawn: 'Withdrawn', expired: 'Expired with no answer' }

export const quoted = (text: string) => `"${text.replace(/[\\"]/g, '\\$&')}"`
const timeOf = (at: number) => `${new Date(at).toISOString().slice(0, 16).replace('T', ' ')} UTC`
const pushOf = ({ id, title }: JobRecord) => `route push ${ONE}${id} --title ${quoted(title)}`

/** A name of the code, such as `large-refund`, as words. */
export const titleOf = (name: string) => name.charAt(0).toUpperCase() + name.slice(1).replace(/[-_]/g, ' ')

/** The row of one job. */
export const rowOf = (job: JobRecord): Block => ({ item: job.id, title: job.title, detail: `${STATES[job.state]} · ${job.asker}`, icon: 'hourglass', action: pushOf(job) })

/** The one row that leads to the jobs that wait; none when no job does. */
export function waitingRow(jobs: JobRecord[]): Block[] {
  if (!jobs.length) return []
  const only = jobs.length === 1 ? jobs[0] : undefined
  return [{ item: LIST, title: `Waiting (${jobs.length})`, detail: only?.title, icon: 'hourglass', action: only ? pushOf(only) : `route push ${LIST} --title Waiting` }]
}

/** The sheet that lists the jobs that wait, then the `recent` ones. */
export const listOf = (waiting: JobRecord[], recent: JobRecord[]): Block[] => [{ frame: '', title: `Waiting (${waiting.length})` }, ...[...waiting, ...recent].map(rowOf)]

/** The list of `facts` on a sheet, each a name and its value, less those with none. */
export const factsOf = (facts: [string, string | undefined][]): Block[] => [
  { box: 'facts', role: 'list', class: 'grow' },
  ...facts.filter(([, value]) => value !== undefined && value !== '').map(([title, detail], index) => ({ item: `fact-${index}`, parent: 'facts', title, detail, selectable: false })),
]

/** The sheet of one job: its facts, and while it waits, the answers that `approval` lets the person give, the main one on the right. */
export function sheetOf(job: JobRecord, approval: Approval): Block[] {
  const { shown, state, due, judge, reason, error, asker, started } = job
  const facts: [string, string | undefined][] = [
    ...Object.entries(JSON.parse(shown ?? '{}')).map(([name, value]): [string, string] => [titleOf(name), String(value)]),
    ['Asked by', asker],
    ['Asked', timeOf(started)],
    ['Expires', state === 'waiting' && due !== undefined ? timeOf(due) : undefined],
    ['Answered by', judge],
    ['Reason', reason],
    ['Why it failed', error],
  ]
  const button = (says: Answer['says'], title: string, more: Block) => ({ button: says, parent: 'answers', title, action: job.approval, close: false, 'data.answer': says, 'data.round': job.round, ...more })
  const answers = approval.isTheirs
    ? [button('reject', 'Reject…', { class: 'grow', shortcut: 'backspace' }), button('approve', 'Approve', { class: 'grow bg-accent', shortcut: 'cmd+return' })]
    : approval.isOwn ? [button('withdraw', 'Withdraw', { class: 'grow' })] : []
  return [
    { frame: '', title: job.title, detail: STATES[state], class: 'gap-inner' },
    ...factsOf(facts),
    ...(state === 'waiting' && answers.length ? [{ box: 'answers', class: 'flex-row gap-inner' }, ...answers] : []),
  ]
}

/** The form that asks why a person rejects `job`. */
export const reasonOf = ({ approval, asker }: JobRecord): Block[] =>
  [{ form: approval, title: 'Reject' }, { field: 'reason', title: 'Why', placeholder: `${asker} sees this`, required: true }, { button: approval, title: 'Reject' }]
