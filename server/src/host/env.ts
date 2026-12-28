import type { ChannelsEnv } from '../channels/env.ts'
import type { KnownAccount } from './access/known-account.ts'
import type { JobBook } from './jobs/job-book.ts'

/** What the Worker of a spot server is given: its bindings and vars, as the `wrangler.toml` beside its `server.toml` names them. */
export interface Env extends ChannelsEnv {
  ACCOUNTS: DurableObjectNamespace<KnownAccount>
  /** The workflow and the record of jobs, for a server whose spots have some. */
  JOBS?: Workflow
  JOB_BOOK?: DurableObjectNamespace<JobBook>
}
