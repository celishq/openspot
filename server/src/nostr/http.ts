import { Account } from './account.ts'
import { isAuthentic, isEvent, type NostrEvent, sha256Hex, tagValue } from './event.ts'
import { Refusal } from '../refusal.ts'
import type { Key } from './key.ts'

/** The kind of a signed HTTP request, from NIP-98. */
export const HTTP_AUTH = 27235

/** The most seconds between a signed request's time and the server's clock. */
export const HTTP_AUTH_SKEW = 60

/** The tag of a signed request that holds the events of the account that signs, each as JSON, oldest first. */
export const ACCOUNT_TAG = 'account'

/** Where a server checks a signed request: its public origin behind a proxy, and the time now in seconds. */
export interface HttpAuthCheck {
  origin?: string
  now?: number
}

/** The event of `kind` that an `Authorization: Nostr <base64>` header holds, whose signature holds; throws a `Refusal` that says why there is none. */
export function authorizationEvent(header: string | null, kind: number): NostrEvent {
  if (!header?.startsWith('Nostr ')) throw new Refusal('The request has no Authorization: Nostr header.')
  let event: unknown
  try {
    event = JSON.parse(atob(header.slice('Nostr '.length)))
  } catch {
    throw new Refusal('The Authorization header is not base64 of an event.')
  }
  if (!isEvent(event) || event.kind !== kind) throw new Refusal(`The Authorization header holds no event of kind ${kind}.`)
  if (!isAuthentic(event)) throw new Refusal('The event does not match its signature.')
  return event
}

/** The event that signed `request`, from its NIP-98 `Authorization: Nostr` header; throws a `Refusal` that says why the header does not hold. */
async function signature(request: Request, check: HttpAuthCheck): Promise<NostrEvent> {
  const event = authorizationEvent(request.headers.get('authorization'), HTTP_AUTH)
  const now = check.now ?? Date.now() / 1000
  if (Math.abs(now - event.created_at) > HTTP_AUTH_SKEW) throw new Refusal(`The event is more than ${HTTP_AUTH_SKEW} seconds from the server's time.`)
  const seen = new URL(request.url)
  const url = check.origin ? `${check.origin}${seen.pathname}${seen.search}` : request.url
  if (tagValue(event, 'u') !== url) throw new Refusal(`The event signs ${tagValue(event, 'u')}, which is not the URL of this request.`)
  if (tagValue(event, 'method') !== request.method) throw new Refusal(`The event signs ${tagValue(event, 'method')}, not ${request.method}.`)
  const body = new Uint8Array(await request.clone().arrayBuffer())
  if (body.length > 0 && tagValue(event, 'payload') !== sha256Hex(body)) throw new Refusal('The event signs another body.')
  return event
}

/** Who signed a request: the id of the signed event, the key, and the account that holds it when the signature carries one. */
export interface Signer {
  id: string
  key: string
  account?: Account
}

/** The key that signed `request`, with its account when the signature carries one; throws a `Refusal` that says why either does not hold. */
export async function verifiedSigner(request: Request, check: HttpAuthCheck = {}): Promise<Signer> {
  const event = await signature(request, check)
  const lines = event.tags.find((tag) => tag[0] === ACCOUNT_TAG)?.slice(1)
  if (!lines?.length) return { id: event.id, key: event.pubkey }
  let events: unknown
  try {
    events = lines.map((line) => JSON.parse(line))
  } catch {
    throw new Refusal('The account of the signature is not JSON.')
  }
  const account = Account.verified(events)
  if (account.key !== event.pubkey) throw new Refusal("The request is not signed by the account's current key.")
  return { id: event.id, key: event.pubkey, account }
}

/**
 * The NIP-98 `Authorization: Nostr` header value by which `key` signs a request of `method` to `url` with `body`, at `now` in seconds,
 * carrying the events of its `account` when they are given, and a nonce, so two requests of one second differ.
 */
export function authorization(key: Key, url: string, method: string, body: string | null, now = Math.floor(Date.now() / 1000), account: NostrEvent[] = []): string {
  const tags = [
    ['u', url],
    ['method', method],
    ['nonce', crypto.randomUUID()],
    ...(body ? [['payload', sha256Hex(new TextEncoder().encode(body))]] : []),
    ...(account.length ? [[ACCOUNT_TAG, ...account.map((event) => JSON.stringify(event))]] : []),
  ]
  return `Nostr ${btoa(JSON.stringify(key.sign({ kind: HTTP_AUTH, created_at: now, tags, content: '' })))}`
}
