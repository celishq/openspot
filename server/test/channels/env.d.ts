import type { ChannelsEnv as Bindings } from '../../src/channels/env.ts'

declare global {
  namespace Cloudflare {
    interface Env extends Bindings {}
  }
}
