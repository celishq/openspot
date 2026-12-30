import { keyHash, type NostrEvent } from '../nostr/event.ts'
import { authorization } from '../nostr/http.ts'
import { Key } from '../nostr/key.ts'

/** A person with an account, whose current key signs. */
export interface Person {
  key: Key
  next: Key
  events: NostrEvent[]
}

/** A person with a new account. */
export function person(): Person {
  const [key, next] = [Key.random(), Key.random()]
  return { key, next, events: [key.sign({ kind: 3060, created_at: 0, tags: [['next', keyHash(next.pubkey)]], content: '' })] }
}

/** `who` after a replacement of the key. */
export function rekeyed(who: Person): Person {
  const next = Key.random()
  const tags = [['o', who.events[0].id], ['e', who.events[who.events.length - 1].id, '', 'prev'], ['next', keyHash(next.pubkey)]]
  return { key: who.next, next, events: [...who.events, who.next.sign({ kind: 3060, created_at: 0, tags, content: '' })] }
}

/** The `[members]` of a `server.toml` that lets in each of `people`, by their names. */
export const membersOf = (people: Record<string, Person>) => `[members]\n${Object.entries(people).map(([name, { events }]) => `${name} = "${events[0].id}"\n`).join('')}`

/** A request of `method` to `path`, a whole URL or a path on localhost, signed by `who`, a key or a person with an account, when one is given, from `ip`. */
export function request(method: string, path: string, body: string | null, who?: Key | Person, ip = '203.0.113.7'): Request {
  const url = new URL(path, 'http://localhost:8792').href
  const headers: Record<string, string> = { 'cf-connecting-ip': ip }
  if (who) headers.authorization = who instanceof Key ? authorization(who, url, method, body) : authorization(who.key, url, method, body, undefined, who.events)
  return new Request(url, { method, body, headers })
}

/** A POST of `body` to `path` on localhost, signed by `who` when one is given, from `ip`. */
export const call = (path: string, body: string, who?: Key | Person, ip?: string) => request('POST', path, body, who, ip)
