import type { Inbox } from './inbox.ts'

/** What the channels are given: the inbox of each, the limits of new channels and of messages, and the most seconds that a call waits. */
export interface ChannelsEnv {
  LIMIT: RateLimit
  SENDS: RateLimit
  HOLD: string
  INBOXES: DurableObjectNamespace<Inbox>
}
