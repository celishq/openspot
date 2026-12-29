import { schnorr } from '@noble/curves/secp256k1.js'
import { sha256 } from '@noble/hashes/sha2.js'
import { bytesToHex, hexToBytes, utf8ToBytes } from '@noble/hashes/utils.js'
import { Refusal } from '../refusal.ts'

/** A Nostr NIP-01 event. */
export interface NostrEvent {
  id: string
  pubkey: string
  created_at: number
  kind: number
  tags: string[][]
  content: string
  sig: string
}

/** The most seconds a signed event may sit from a server's clock. */
export const CLOCK_SKEW = 300

const HEX = (length: number) => new RegExp(`^[0-9a-f]{${length}}$`)

/** The id of an event: the sha256 of its NIP-01 serialization. */
export function eventId(event: Omit<NostrEvent, 'id' | 'sig'>): string {
  const serial = JSON.stringify([0, event.pubkey, event.created_at, event.kind, event.tags, event.content])
  return bytesToHex(sha256(utf8ToBytes(serial)))
}

/** Whether the value has an event's shape: hex keys and signature, whole time and kind, tags of strings. */
export function isEvent(value: unknown): value is NostrEvent {
  const event = value as NostrEvent
  return (
    typeof event === 'object' && event !== null &&
    typeof event.id === 'string' && HEX(64).test(event.id) &&
    typeof event.pubkey === 'string' && HEX(64).test(event.pubkey) &&
    typeof event.sig === 'string' && HEX(128).test(event.sig) &&
    Number.isSafeInteger(event.created_at) && event.created_at >= 0 &&
    Number.isInteger(event.kind) && event.kind >= 0 && event.kind <= 65535 &&
    typeof event.content === 'string' &&
    Array.isArray(event.tags) && event.tags.every((tag) => Array.isArray(tag) && tag.every((part) => typeof part === 'string'))
  )
}

/** Whether the event's id is the hash of its content and its signature is its key's. */
export function isAuthentic(event: NostrEvent): boolean {
  return eventId(event) === event.id && isSigned(event)
}

/** Returns the value as an event whose id and signature hold, or throws a `Refusal`. */
export function verifiedEvent(value: unknown): NostrEvent {
  if (!isEvent(value)) throw new Refusal('An event is not well formed.')
  if (eventId(value) !== value.id) throw new Refusal(`Event ${value.id} does not match its id.`)
  if (!isSigned(value)) throw new Refusal(`Event ${value.id} does not match its signature.`)
  return value
}

/** Whether the event's signature of its id is its key's. */
function isSigned(event: NostrEvent): boolean {
  try {
    return schnorr.verify(hexToBytes(event.sig), hexToBytes(event.id), hexToBytes(event.pubkey))
  } catch {
    return false
  }
}

/** The second part of the first tag with this name, if any. */
export function tagValue(event: NostrEvent, name: string): string | undefined {
  return event.tags.find((tag) => tag[0] === name)?.[1]
}

/** The id that the event's `["e", id, "", "prev"]` tag names, if any. */
export function previousId(event: NostrEvent): string | undefined {
  return event.tags.find((tag) => tag[0] === 'e' && tag[3] === 'prev')?.[1]
}

/** The sha256 of a 32-byte public key, as hex. */
export function keyHash(pubkey: string): string {
  return bytesToHex(sha256(hexToBytes(pubkey)))
}

/** The sha256 of these bytes, as lowercase hex. */
export function sha256Hex(bytes: Uint8Array): string {
  return bytesToHex(sha256(bytes))
}
