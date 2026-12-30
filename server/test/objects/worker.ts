import { automaticRunsClass } from '../../src/automatic/automatic-runs.ts'
import type { ServerBuild } from '../../src/server-build.ts'

export { KnownAccount } from '../../src/access/known-account.ts'
export { JobRecords } from '../../src/jobs/job-records.ts'

/** What each run of the schedule got, and what the next ones do. */
export const nights = { heard: [] as Record<string, unknown>[], work: async () => {} }

const spot = { inputs: {}, settings: {}, bindings: {}, toml: '', title: 'Nights' }

/** A server of one spot that runs at 2 at night. */
export const build: ServerBuild = {
  config: { members: {}, roles: {}, settings: {}, log: 'stdout' },
  served: {
    nights: {
      ...spot,
      schedule: ['0 2 * * *'],
      handlers: {
        schedule: async (input, env) => {
          nights.heard.push({ ...input, id: env.call.id, caller: env.caller })
          await nights.work()
        },
      },
    },
    nothing: { ...spot, schedule: ['0 2 * * *'], handlers: {} },
  },
}

export const AutomaticRuns = automaticRunsClass(build)
export default {}
