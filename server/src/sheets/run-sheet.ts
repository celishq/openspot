import type { DueLine } from '../automatic/due-lines.ts'
import type { Run } from '../automatic/run-list.ts'
import { SCHEDULE } from '../automatic/words.ts'
import type { JobRecord, State } from '../jobs/job-records.ts'
import type { TimeZone } from '../time-zone.ts'
import { type Block, factsOf, pushOf, STATES, titleOf } from './block.ts'
import { rowOf } from './job-sheet.ts'

/** The route of the sheet that lists the automatic runs of a spot, and the starts of the routes of one run and of one of its set times. */
export const RUNS = 'automatic'
export const RUN = `${RUNS}/run/`
export const TIME = `${RUNS}/time/`

/** A run with the jobs that it started. */
export type WholeRun = Run & { jobs: JobRecord[] }

const TITLE = 'Automatic Runs'
const ICONS: Partial<Record<Run['state'] | State, string>> = { running: 'hourglass', waiting: 'hourglass', done: 'checkmark.circle' }

/** Where a run stands with its jobs: a job that didn't end well tells more than a run that only started it. */
function standOf({ state, error, jobs }: WholeRun): { state: Run['state'] | State; error?: string } {
  const open = jobs.find((job) => job.state === 'running' || job.state === 'waiting')
  return state === 'done' ? (jobs.find((job) => job.state === 'failed') ?? open ?? jobs.find((job) => job.state !== 'done') ?? { state }) : { state, error }
}

/** The sheets of the automatic runs of a spot, whose times are those of `zone`. */
export class RunSheet {
  private readonly zone: TimeZone

  constructor(zone: TimeZone) {
    this.zone = zone
  }

  /** The one row that leads to the runs, with how the last of them ended. */
  leading(last?: WholeRun): Block {
    return { item: 'automatic-runs', title: TITLE, detail: last && this.detailOf(last), icon: 'clock.arrow.circlepath', action: pushOf(RUNS, TITLE) }
  }

  /** The set times of a spot, then its last runs. */
  list(lines: DueLine[], runs: WholeRun[]): Block[] {
    return [
      { frame: '', title: TITLE, ...(lines.length || runs.length ? {} : { detail: 'None yet' }) },
      ...lines.map(({ cron, due }, index) => ({ item: `time-${index}`, section: 'Set times', title: cron, detail: `Next at ${this.zone.wordsOf(due)}`, icon: 'calendar.badge.clock', action: pushOf(`${TIME}${index}`, cron) })),
      ...runs.map((run) => ({ item: run.id, section: 'Last runs', title: this.titleOf(run), detail: this.detailOf(run), icon: ICONS[standOf(run).state] ?? 'exclamationmark.triangle', action: pushOf(`${RUN}${run.id}`, this.titleOf(run)) })),
    ]
  }

  /** One set time, with the button that runs it now. */
  time({ cron, due }: DueLine): Block[] {
    return [
      { frame: '', title: cron, class: 'gap-inner' },
      ...factsOf([['Next', this.zone.wordsOf(due)], ['Time zone', this.zone.name]]),
      { box: 'answers', class: 'flex-row gap-inner' },
      { button: 'press', parent: 'answers', title: 'Run Now', close: false, class: 'grow bg-accent', shortcut: 'cmd+return', 'data.cron': cron },
    ]
  }

  /** One run: how it ended, why, and each job that it started. */
  one(run: WholeRun): Block[] {
    const { started, ended, due, by, jobs, tries } = run
    const { state, error } = standOf(run)
    const late = due === undefined ? 0 : Math.floor((started - due) / 60_000)
    return [
      { frame: '', title: this.titleOf(run), detail: STATES[state], class: 'gap-inner' },
      ...factsOf([
        ['Why', error],
        ['Started', this.zone.wordsOf(started)],
        ['Started by', by],
        ['Late', late > 0 ? `${late} min` : undefined],
        ['Took', ended === undefined ? undefined : `${((ended - started) / 1000).toFixed(1)} s`],
        ['Tries', tries > 1 ? String(tries) : undefined],
      ]),
      ...jobs.map((job) => ({ ...rowOf(job), parent: 'facts', section: 'Jobs' })),
    ]
  }

  private titleOf({ word, cron }: Run): string {
    return word === SCHEDULE && cron !== undefined ? cron : titleOf(word)
  }

  private detailOf(run: WholeRun): string {
    const { state, error } = standOf(run)
    return [STATES[state], this.zone.wordsOf(run.started), error].filter(Boolean).join(' · ')
  }
}
