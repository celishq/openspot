import type { Env as Bindings } from '../../src/host/env.ts'

declare global {
  namespace Cloudflare {
    interface Env extends Bindings {}
  }
}
