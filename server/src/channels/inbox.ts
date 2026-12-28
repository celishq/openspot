import { hexOf } from '../nostr/address.ts'
import { CLOCK_SKEW, isAuthentic, type NostrEvent, tagValue } from '../nostr/event.ts'
import { type Filter, matches } from '../nostr/filter.ts'
import { DELETION, GIFT, RECORD, VANISH } from '../nostr/kinds.ts'
import { RelayObject } from '../nostr/relay/relay-object.ts'
import type { Session } from '../nostr/relay/session.ts'
import type { Refused } from '../nostr/refusal.ts'
import type { ChannelsEnv } from './env.ts'
import { HeldCalls } from './held-calls.ts'
import { GONE } from './post.ts'

/** How a message ended for its sender: with the gift that answers it, or without one. `pending` is a wait that the hold cut short. */
export type Outcome = { answer: NostrEvent } | { status: 'pending' | 'closed' | 'timeout' }

/** When a message ends, in seconds, whether its sender waits for its answer, and whether it takes the place of the pending one. */
export type Taking = { due: number; waits: boolean; changes: boolean }

type State = 'pending' | 'answered' | 'removed' | 'timeout'
type Row = { message: string; gift: string | null; version: string; waits: number; due: number; gift_due: number; answer: string | null; state: State }

/** The name of a channel's card among the records of its key. */
export const CARD = 'openspot.channel'

const KEEP = { least: 60, most: 604_800 }
const KEPT = 3_600_000
const GIFTS = 50
const ROWS = 500
const EVENT_LIMIT = 1_000_000
const COLUMNS = 'message, gift, version, waits, due, gift_due, answer, state'
const ENDED = { answered: 'The message has its answer.', removed: 'The message was taken back.', timeout: "The message's time ran out." }
const NONE: Refused = { status: 404, error: 'There is no message with this receipt.' }

const idsOf = (event: NostrEvent) => event.tags.filter(([name]) => name === 'e').map(([, id]) => id)

/**
 * The inbox of one channel: a relay that keeps gifts for the channel's key and shows them to it alone. The key makes the channel by its
 * card, deletes each gift it took, answers a message with a gift to its receipt, and removes the channel by a request to vanish. A
 * message is known by the public key that sealed it, whose secret half is its sender's receipt, and its version by the id of its gift. An alarm drops its gift at the gift's expiration, and ends the message at its due
 * time.
 */
export class Inbox extends RelayObject<ChannelsEnv> {
  private readonly calls = new HeldCalls<Outcome | Refused>()

  private get sql() {
    return this.ctx.storage.sql
  }

  private get isMade(): boolean {
    return this.sql.exec("SELECT 1 FROM sqlite_master WHERE name = 'channel'").toArray().length > 0
  }

  private row(message: string): Row | undefined {
    return this.sql.exec<Row>(`SELECT ${COLUMNS} FROM messages WHERE message = ?`, message).toArray()[0]
  }

  private async schedule(): Promise<void> {
    const next = this.sql.exec<{ due: number | null }>('SELECT MIN(CASE WHEN gift IS NULL THEN due ELSE MIN(due, gift_due) END) AS due FROM messages').one().due
    if (next === null) await this.ctx.storage.deleteAlarm()
    else await this.ctx.storage.setAlarm(next)
  }

  /** How many seconds the channel keeps a message, or none when there is no channel. */
  keep(): number | undefined {
    return this.isMade ? this.sql.exec<{ keep: number }>('SELECT keep FROM channel').one().keep : undefined
  }

  /** When the sender of the pending message `message` stops waiting, in seconds, or none when it doesn't wait. */
  waitOf(message: string): number | undefined {
    const found = this.isMade ? this.row(message) : undefined
    return found?.state === 'pending' && found.waits ? Math.floor(found.due / 1000) : undefined
  }

  /** Takes `gift` as the message `message`, which ends at `due` in seconds: a new one, or with `changes` in place of the pending one. */
  async take(gift: NostrEvent, message: string, { due, waits, changes }: Taking): Promise<Refused | undefined> {
    if (!this.isMade) return GONE
    const text = JSON.stringify(gift)
    if (text.length > EVENT_LIMIT) return { status: 413, error: 'The text is too large once it is locked.' }
    const found = this.row(message)
    if (changes && found?.state !== 'pending') return found ? { status: 409, error: ENDED[found.state], reason: found.state } : NONE
    if (!found?.gift && this.sql.exec<{ count: number }>('SELECT COUNT(*) AS count FROM messages WHERE gift IS NOT NULL').one().count >= GIFTS) {
      return { status: 429, error: `${GIFTS} messages wait for the Mac already.` }
    }
    this.sql.exec(`INSERT OR REPLACE INTO messages (${COLUMNS}) VALUES (?, ?, ?, ?, ?, ?, NULL, 'pending')`, message, text, gift.id, waits ? 1 : 0, due * 1000, endOf(gift))
    this.sql.exec('DELETE FROM messages WHERE gift IS NULL AND waits = 0 AND rowid NOT IN (SELECT rowid FROM messages ORDER BY rowid DESC LIMIT ?)', ROWS)
    await this.schedule()
    this.deliver(gift)
    return undefined
  }

  /** Takes back the pending message `message`: `gift` tells the Mac so, and each call that waits gets `closed`. */
  async takeBack(gift: NostrEvent, message: string): Promise<Refused | undefined> {
    if (!this.isMade) return GONE
    const found = this.row(message)
    if (found?.state === 'answered') return { status: 409, error: ENDED.answered, reason: 'answered' }
    if (found?.state !== 'pending') return NONE
    this.sql.exec("UPDATE messages SET state = 'removed', gift = ?, version = ?, gift_due = ?, due = MAX(due, ?) WHERE message = ?", JSON.stringify(gift), gift.id, endOf(gift), Date.now() + KEPT, message)
    await this.schedule()
    this.calls.end(message, { status: 'closed' })
    this.deliver(gift)
    return undefined
  }

  /** How the message `message` ended, held up to `HOLD` seconds for it. */
  async outcome(message: string): Promise<Outcome | Refused> {
    if (!this.isMade) return GONE
    const found = this.row(message)
    if (found?.state === 'pending') {
      this.sql.exec('UPDATE messages SET waits = 1 WHERE message = ?', message)
      return this.calls.hold(message, Number(this.env.HOLD) * 1000, { status: 'pending' })
    }
    if (found?.state === 'timeout') return { status: 'timeout' }
    if (found?.state === 'removed') return { status: 'closed' }
    if (!found?.answer) return NONE
    return { answer: JSON.parse(found.answer) }
  }

  /** Drops each gift past its expiration, ends each message past its due time, a waited one with `timeout`, and forgets each that is over. */
  async alarm(): Promise<void> {
    if (!this.isMade) return
    const now = Date.now()
    this.sql.exec('UPDATE messages SET gift = NULL WHERE gift_due <= ?', now)
    this.sql.exec("DELETE FROM messages WHERE due <= ? AND (state != 'pending' OR waits = 0)", now)
    for (const { message } of this.sql.exec<Row>(`SELECT ${COLUMNS} FROM messages WHERE due <= ?`, now).toArray()) {
      this.sql.exec("UPDATE messages SET state = 'timeout', gift = NULL, due = ? WHERE message = ?", now + KEPT, message)
      this.calls.end(message, { status: 'timeout' })
    }
    await this.schedule()
  }

  protected refusalOfReader(session: Session): string | null {
    if (session.pubkey === null) return 'auth-required: sign in with the key of the channel'
    if (session.pubkey !== keyOf(session)) return 'restricted: the channel is of another key'
    return this.isMade ? null : 'error: there is no channel; send its card first'
  }

  protected found(filters: Filter[], session: Session): NostrEvent[] {
    const rows = this.sql.exec<{ gift: string }>('SELECT gift FROM messages WHERE gift IS NOT NULL ORDER BY rowid').toArray()
    return rows.map(({ gift }) => JSON.parse(gift) as NostrEvent).filter((gift) => this.shows(gift, session) && filters.some((filter) => matches(gift, filter)))
  }

  protected shows(event: NostrEvent, session: Session): boolean {
    return session.pubkey !== null && session.pubkey === tagValue(event, 'p')
  }

  protected async admit(event: NostrEvent, session: Session): Promise<[boolean, string]> {
    if (session.pubkey === null) return [false, 'auth-required: sign in with the key of the channel']
    if (session.pubkey !== keyOf(session)) return [false, 'restricted: the channel is of another key']
    if (!isAuthentic(event)) return [false, 'invalid: bad signature']
    if (event.kind === GIFT) return this.answer(event)
    if (event.pubkey !== session.pubkey) return [false, 'restricted: the event is of another key']
    if (Math.abs(Date.now() / 1000 - event.created_at) > CLOCK_SKEW) return [false, 'invalid: stale event']
    if (event.kind === RECORD) return this.make(event, session)
    if (event.kind === DELETION) return this.drop(event)
    if (event.kind === VANISH) return this.vanish()
    return [false, `blocked: a channel takes no kind ${event.kind}`]
  }

  /** Makes the channel, or changes how long it keeps a message, by its card. */
  private async make(card: NostrEvent, { ip }: Session): Promise<[boolean, string]> {
    const keep = Number(tagValue(card, 'keep'))
    if (tagValue(card, 'd') !== CARD || !Number.isInteger(keep) || keep < KEEP.least || keep > KEEP.most) return [false, `invalid: a card says how long the channel keeps a message, ${KEEP.least} to ${KEEP.most} seconds`]
    if (this.isMade) {
      this.sql.exec('UPDATE channel SET keep = ?', keep)
      return [true, '']
    }
    if (!(await this.env.LIMIT.limit({ key: `channels/${ip}` })).success) return [false, 'rate-limited: too many new channels in a minute']
    this.sql.exec(`
      CREATE TABLE IF NOT EXISTS messages (message TEXT PRIMARY KEY, gift TEXT, version TEXT NOT NULL, waits INTEGER NOT NULL, due INTEGER NOT NULL, gift_due INTEGER NOT NULL, answer TEXT, state TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS channel (keep INTEGER NOT NULL, made INTEGER NOT NULL);
    `)
    this.sql.exec('INSERT INTO channel (keep, made) VALUES (?, ?)', keep, Date.now())
    return [true, '']
  }

  /** Drops each gift that the channel's key names, since its Mac has it. */
  private drop(event: NostrEvent): [boolean, string] {
    if (!this.isMade) return [false, 'error: there is no channel']
    for (const id of idsOf(event)) this.sql.exec('UPDATE messages SET gift = NULL WHERE version = ?', id)
    return [true, '']
  }

  /** Gives `gift` to the sender of the message it answers; the first answer to its newest words wins. The same gift may come again, since its Mac may not know that it arrived. */
  private async answer(gift: NostrEvent): Promise<[boolean, string]> {
    const found = this.isMade ? this.row(tagValue(gift, 'p') ?? '') : undefined
    if (!found) return [false, 'blocked: gone']
    if (found.answer && (JSON.parse(found.answer) as NostrEvent).id === gift.id) return [true, 'duplicate: the message has this answer']
    if (found.state !== 'pending') return [false, `blocked: ${found.state}`]
    if (tagValue(gift, 'e') !== found.version) return [false, 'blocked: changed']
    const text = JSON.stringify(gift)
    if (text.length > EVENT_LIMIT) return [false, 'invalid: the answer is too large']
    this.calls.end(found.message, { answer: gift })
    this.sql.exec("UPDATE messages SET state = 'answered', gift = NULL, answer = ?, due = ? WHERE message = ?", text, Date.now() + KEPT, found.message)
    await this.schedule()
    return [true, '']
  }

  /** Removes the channel with all it holds, and ends each call that waits with 404. */
  private async vanish(): Promise<[boolean, string]> {
    await this.ctx.storage.deleteAlarm()
    await this.ctx.storage.deleteAll()
    this.calls.endAll(GONE)
    return [true, '']
  }
}

/** When `gift` expires, in milliseconds. */
const endOf = (gift: NostrEvent) => Number(tagValue(gift, 'expiration')) * 1000

/** The key of the channel whose address `session` was reached at. */
const keyOf = ({ url }: Session) => hexOf(new URL(url).pathname.split('/').pop() ?? '')
