import { eventId, isAuthentic, isEvent, type NostrEvent, tagValue } from './event.ts'
import { Key } from './key.ts'
import { GIFT, MESSAGE, SEAL } from './kinds.ts'

/** The most seconds that the outside of a gift says it is older than it is, as NIP-59 asks. */
const SHIFT = 172_800

/** What a gift holds: a NIP-17 message, which only its seal signs. */
export type Message = Omit<NostrEvent, 'sig'>

const shifted = (now: number) => now - (crypto.getRandomValues(new Uint32Array(1))[0] % SHIFT)

/** `content` with its `tags`, sealed by `from` and wrapped by a key made for it, so that only `to` opens it (NIP-59), until `expiration` (NIP-40). `answers` names on the outside the gift that this one answers. */
export function wrapped({ content, tags, kind = MESSAGE }: Pick<Message, 'content' | 'tags'> & { kind?: number }, from: Key, to: string, { now = Math.floor(Date.now() / 1000), expiration, answers }: { now?: number; expiration?: number; answers?: string } = {}): NostrEvent {
  const message = { pubkey: from.pubkey, created_at: now, kind, tags: [['p', to], ...tags], content }
  const seal = from.sign({ kind: SEAL, created_at: shifted(now), tags: [], content: from.conversation(to).lock(JSON.stringify({ id: eventId(message), ...message })) })
  const outside = Key.random()
  return outside.sign({
    kind: GIFT,
    created_at: shifted(now),
    tags: [['p', to], ...(expiration === undefined ? [] : [['expiration', String(expiration)]]), ...(answers === undefined ? [] : [['e', answers]])],
    content: outside.conversation(to).lock(JSON.stringify(seal)),
  })
}

/** The message of `gift` for its reader `key`; its `pubkey` is who sealed it. Throws when the gift is for another key, was changed, or names another sender. */
export function opened(gift: NostrEvent, key: Key): Message {
  if (gift.kind !== GIFT || tagValue(gift, 'p') !== key.pubkey || !isAuthentic(gift)) throw new Error('This is no gift for the key.')
  const seal: unknown = JSON.parse(key.conversation(gift.pubkey).open(gift.content))
  if (!isEvent(seal) || seal.kind !== SEAL || !isAuthentic(seal)) throw new Error('The seal of the gift does not hold.')
  const message = JSON.parse(key.conversation(seal.pubkey).open(seal.content))
  if (!isEvent({ ...message, sig: seal.sig }) || eventId(message) !== message.id) throw new Error('The message of the gift is not well formed.')
  if (message.pubkey !== seal.pubkey) throw new Error('The message names another sender than its seal.')
  return message
}
