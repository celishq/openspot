import { addressOf, hexOf } from '../nostr/address.ts'
import { opened, wrapped } from '../nostr/gift.ts'
import { Key } from '../nostr/key.ts'
import { DELETION } from '../nostr/kinds.ts'
import { fieldsOf, frameOf } from '../frame/lines.ts'
import { type Refused, refused } from '../nostr/refusal.ts'
import type { ChannelsEnv } from './env.ts'
import type { Outcome } from './inbox.ts'
import { GONE, inboxOf, openChannel, post, TEXT_LIMIT } from './post.ts'

/** The seconds in which a message takes an answer when its sender names no time, and the most that it can name. */
const ANSWER = { usual: 86_400, most: 604_800 }
const UNITS: Record<string, number> = { s: 1, m: 60, h: 3600, d: 86_400 }

const refusal = (status: number, error: string) => refused({ status, error })
const text = (body: string, status = 200) => new Response(body, { status, headers: { 'content-type': 'text/plain; charset=utf-8' } })
const done = (result: Refused | undefined) => (result ? refused(result) : text(''))

/** The key of a receipt, or none for a text that is no key. */
function receiptOf(given: string): Key | undefined {
  const secret = hexOf(given)
  try {
    return secret ? Key.fromHex(secret) : undefined
  } catch {
    return undefined
  }
}

/** The seconds of a time such as `90s`, `10m`, `2h` or `7d`, or none for another text. */
function secondsOf(time: string): number | undefined {
  const [, count, unit] = /^([1-9]\d{0,6})([smhd])$/.exec(time) ?? []
  return count === undefined ? undefined : Number(count) * UNITS[unit]
}

/** `lines` as they are, or as a JSON object when `request` accepts that. */
function answered(request: Request, lines: string, status = 200): Response {
  if (!request.headers.get('accept')?.includes('application/json')) return text(lines, status)
  return Response.json(Object.fromEntries(fieldsOf(lines).map(({ key, value }) => [key, value])), { status })
}

/** What the sender with the key `receipt` gets: the words of the answer, which only that key opens, or how the message ended. */
function ended(request: Request, receipt: Key, result: Outcome | Refused): Response {
  if ('error' in result) return refused(result)
  if ('answer' in result) return answered(request, opened(result.answer, receipt).content)
  if (result.status === 'pending') return answered(request, frameOf([{ receipt: addressOf(receipt.secretHex), status: result.status }]), 202)
  return answered(request, frameOf([{ status: result.status }]))
}

/**
 * The web door of the channels: answers a call under `/channels`, whose path after it is `parts`. It locks what arrives for the key of the
 * channel, and keeps, reads and logs none of it. A sender posts a text to `/channels/<address>` and gets a receipt, or with `?wait` its
 * answer. At `/channels/<address>/<receipt>` it reads the answer, puts another text in place of the first, or takes it back. The Mac
 * connects to `/channels/<address>` with a websocket.
 */
export async function channels(request: Request, env: ChannelsEnv, parts: string[]): Promise<Response> {
  const { method } = request
  const [address, given, ...more] = parts
  const key = hexOf(address ?? '')
  if (!key || more.length) return refused(GONE)
  if (method === 'GET' && given === undefined) return inboxOf(env, key).fetch(request)
  const known = given === undefined ? undefined : receiptOf(given)
  if (given !== undefined && !known) return refusal(404, 'There is no message with this receipt.')
  if (!(known ? ['GET', 'PUT', 'DELETE'] : ['POST']).includes(method)) return refusal(405, `A channel takes no ${method} here.`)
  const receipt = known ?? Key.random()
  if (method === 'GET') return ended(request, receipt, await inboxOf(env, key).outcome(receipt.pubkey))
  const channel = await openChannel(env, key)
  if ('error' in channel) return refused(channel)
  const { inbox, keep } = channel
  const now = Math.floor(Date.now() / 1000)
  if (method === 'DELETE') return done(await inbox.takeBack(wrapped({ kind: DELETION, content: '', tags: [] }, receipt, key, { expiration: now + keep }), receipt.pubkey))
  const wait = new URL(request.url).searchParams.get('wait')
  const time = wait ? secondsOf(wait) : Math.max(keep, ANSWER.usual)
  if (time === undefined) return refusal(400, 'wait takes a time such as 90s, 10m or 2h.')
  const body = await request.arrayBuffer()
  if (body.byteLength > TEXT_LIMIT) return refusal(413, `The text is over ${TEXT_LIMIT / 1024} KB.`)
  const content = new TextDecoder().decode(body)
  if (!content.trim()) return refusal(400, 'The text is empty.')
  const earlier = wait === null && known ? await inbox.waitOf(receipt.pubkey) : undefined
  const due = earlier ?? now + Math.min(ANSWER.most, time)
  const waits = wait !== null || earlier !== undefined
  const fault = await post(channel, { content, tags: waits ? [['wait', String(due)]] : [] }, { receipt, due, waits, changes: known !== undefined })
  if (fault) return refused(fault)
  return wait === null ? answered(request, frameOf([{ receipt: addressOf(receipt.secretHex) }])) : ended(request, receipt, await inbox.outcome(receipt.pubkey))
}
