import { CLOCK_SKEW, isAuthentic, type NostrEvent, tagValue } from '../event.ts'
import type { Filter } from '../filter.ts'
import { CLIENT_AUTH } from '../kinds.ts'

/** One socket, as its attachment keeps it: where it was reached, its NIP-42 challenge, the key that answered it, null before AUTH, its subscriptions by their ids, when it opened, in seconds, and the IP it came from. */
export type Session = {
  url: string
  challenge: string
  pubkey: string | null
  subscriptions: Map<string, Filter[]>
  opened_at?: number
  ip?: string
}

/** A fresh session for the socket that `request` opens. */
export function opened({ url, headers }: Request): Session {
  return { url, challenge: crypto.randomUUID(), pubkey: null, subscriptions: new Map(), opened_at: Math.floor(Date.now() / 1000), ip: headers.get('cf-connecting-ip') ?? 'unknown' }
}

/** Why a kind 22242 event does not authenticate the session, or null when it does. */
export function authRefusal(event: NostrEvent, session: Session, now: number): string | null {
  if (event.kind !== CLIENT_AUTH) return `invalid: kind ${event.kind} is not an auth event`
  if (tagValue(event, 'challenge') !== session.challenge) return 'invalid: wrong challenge'
  if (!sameHost(tagValue(event, 'relay'), session.url)) return 'invalid: the auth event names another relay'
  if (Math.abs(now - event.created_at) > CLOCK_SKEW) return 'invalid: stale auth event'
  if (!isAuthentic(event)) return 'invalid: bad signature'
  return null
}

function sameHost(stated: string | undefined, reached: string): boolean {
  try {
    return !!stated && new URL(stated).host.toLowerCase() === new URL(reached).host.toLowerCase()
  } catch {
    return false
  }
}
