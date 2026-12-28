import { wrapped } from '../nostr/gift.ts'
import { Key } from '../nostr/key.ts'
import type { Refused } from '../nostr/refusal.ts'
import type { ChannelsEnv } from './env.ts'
import type { Inbox } from './inbox.ts'

/** The most bytes of text in one message. */
export const TEXT_LIMIT = 262_144

export const GONE: Refused = { status: 404, error: 'There is no channel at this address. Copy the address again in Openspot, or make a new channel.' }

/** A channel that a door can send to now: its key, its inbox, and how many seconds it keeps a message. */
export type OpenChannel = { key: string; inbox: DurableObjectStub<Inbox>; keep: number }

/** What a door read: the words, with what else it knows of them, such as their sender, as tags. */
export type Words = { content: string; tags: string[][] }

type Terms = { receipt?: Key; due?: number; waits?: boolean; changes?: boolean }

export const inboxOf = (env: ChannelsEnv, channel: string) => env.INBOXES.get(env.INBOXES.idFromName(channel))

/** The channel with the key `key`, or why no door can send to it now. */
export async function openChannel(env: ChannelsEnv, key: string | undefined): Promise<OpenChannel | Refused> {
  if (!key) return GONE
  const inbox = inboxOf(env, key)
  const keep = await inbox.keep()
  if (keep === undefined) return GONE
  if (!(await env.SENDS.limit({ key: `channels/${key}` })).success) return { status: 429, error: 'This channel took too many messages in a minute.' }
  return { key, inbox, keep }
}

/** Locks `words` for the key of `channel` with the key `receipt`, and puts them in its inbox, or says why not. */
export async function post({ key, inbox, keep }: OpenChannel, { content, tags }: Words, { receipt = Key.random(), due, waits = false, changes = false }: Terms = {}): Promise<Refused | undefined> {
  const now = Math.floor(Date.now() / 1000)
  const kept = now + keep
  const gift = wrapped({ content, tags }, receipt, key, { now, expiration: Math.min(kept, due ?? kept) })
  return inbox.take(gift, receipt.pubkey, { due: due ?? kept, waits, changes })
}
