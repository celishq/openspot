import type { Run } from '../automatic/run-list.ts'
import type { State } from '../jobs/job-records.ts'

/** One block of a sheet that the server draws itself. */
export type Block = Record<string, unknown>

/** Each state of a job or of an automatic run, as words. */
export const STATES: Record<Run['state'] | State, string> = { running: 'Running', waiting: 'Waiting for approval', done: 'Done', refused: 'Refused', failed: 'Failed', rejected: 'Rejected', withdrawn: 'Withdrawn', expired: 'Expired with no answer' }

/** The action that opens the sheet of `route`, named `title`. */
export const pushOf = (route: string, title: string) => `route push ${route} --title "${title.replace(/[\\"]/g, '\\$&')}"`

/** A name of the code, such as `large-refund`, as words. */
export const titleOf = (name: string) => name.charAt(0).toUpperCase() + name.slice(1).replace(/[-_]/g, ' ')

/** The list of `facts` on a sheet, each a name and its value, less those with none. */
export const factsOf = (facts: [string, string | undefined][]): Block[] => [
  { box: 'facts', role: 'list', class: 'grow' },
  ...facts.filter(([, value]) => value !== undefined && value !== '').map(([title, detail], index) => ({ item: `fact-${index}`, parent: 'facts', title, detail, selectable: false })),
]
