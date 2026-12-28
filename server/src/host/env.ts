import type { ChannelsEnv } from '../channels/env.ts'
import type { KnownAccount } from './access/known-account.ts'

/** What the Worker of a spot server is given: its bindings and vars, as the `wrangler.toml` beside its `server.toml` names them. */
export interface Env extends ChannelsEnv {
  ACCOUNTS: DurableObjectNamespace<KnownAccount>
}
