import type { ChannelsEnv } from '../../src/channels/env.ts'
import { channels } from '../../src/channels/web-door.ts'

export { Inbox } from '../../src/channels/inbox.ts'
export default {
  fetch: (request: Request, env: ChannelsEnv) => channels(request, env, new URL(request.url).pathname.split('/').slice(2).filter(Boolean)),
}
