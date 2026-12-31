import type { ChannelsEnv } from './channels/env.ts'
import type { AutomaticRuns } from './automatic/automatic-runs.ts'
import type { KnownAccount } from './access/known-account.ts'
import type { JobRecords } from './jobs/job-records.ts'

/** What the Worker of a spot server is given: its bindings and vars, as the `wrangler.toml` beside its `server.toml` names them. */
export interface Env extends ChannelsEnv {
  ACCOUNTS: DurableObjectNamespace<KnownAccount>
  /** The workflow and the record of jobs, for a server whose spots have some. */
  JOBS?: Workflow
  JOB_RECORDS?: DurableObjectNamespace<JobRecords>
  /** The clock and the runs of each spot that runs by itself, for a server that has some. */
  RUNS?: DurableObjectNamespace<AutomaticRuns>
}
