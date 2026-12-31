import { bodyWithin } from '../body.ts'
import { Refusal } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import { type Outcome, runAsSpot } from './run-as-spot.ts'
import { runsOf } from './spot-runs.ts'
import { WEBHOOK } from './words.ts'

const MEGABYTES = 2
const REASON = 200
const TYPES = /^(text\/plain|application\/([\w.-]+\+)?json)\s*(;|$)/i

/** The spot whose webhook has the address `pathname`, when it's one. */
export function webhookOf(pathname: string, { spots }: SpotServer): Spot | undefined {
  const [, id] = /^\/spots\/([^/]+)\/webhook$/.exec(pathname) ?? []
  return id !== undefined && Object.hasOwn(spots, id) && spots[id].automatic.includes(WEBHOOK) ? spots[id] : undefined
}

/** How a webhook ended that gave `result`: a `Response` of text or JSON, of which the status, the type, the headers that start with `x-` and the words go out, or anything else, which is a plain 200. */
async function outcomeOf(result: unknown): Promise<Outcome<Response>> {
  if (!(result instanceof Response)) return { state: 'done', result: new Response(null) }
  const { status, headers } = result
  const [words, type] = [await result.text(), headers.get('content-type') ?? 'text/plain; charset=utf-8']
  if (words && !TYPES.test(type)) throw new Error(`A webhook answers text or JSON, and this one gave ${type}.`)
  const answer = new Response(words || null, { status, headers: { ...Object.fromEntries([...headers].filter(([name]) => name.startsWith('x-'))), ...(words ? { 'content-type': type } : {}), 'x-content-type-options': 'nosniff' } })
  return status < 400 ? { state: 'done', result: answer } : { state: status < 500 ? 'refused' : 'failed', result: answer, error: words.slice(0, REASON) || `It answered ${status}.` }
}

/**
 * Hands `sent` to the function `webhook` of `spot`, with its body untouched, of at most 2 MB, and gives what that answers. An error answers
 * its own status, or 500 with no reason, since anyone may call; the reason goes to the log and the runs of the spot.
 */
export async function answerWebhook(server: SpotServer, spot: Spot, sent: Request, wait: (work: Promise<unknown>) => void): Promise<Response> {
  const started = Date.now()
  const body = await bodyWithin(sent, MEGABYTES * 1024 * 1024)
  if (!body) return new Refusal(`The body is over ${MEGABYTES} MB.`, 413).answer()
  const { pathname, search } = new URL(sent.url)
  const input = new Request(`${server.originOf(sent)}${pathname}${search}`, { method: sent.method, headers: sent.headers, ...(body.length ? { body } : {}) })
  const id = crypto.randomUUID()
  const { state, result, error, refusal } = await runAsSpot(server, spot, { id, word: WEBHOOK, input, ip: sent.headers.get('cf-connecting-ip') ?? 'unknown' }, outcomeOf)
  wait(keep())
  return result ?? (refusal ?? new Refusal('The spot failed.', 500)).answer()

  async function keep(): Promise<void> {
    try {
      await runsOf(server.env, spot.id).keep({ id, word: WEBHOOK, state, error, started, ended: Date.now(), tries: 1 })
    } catch (why) {
      console.error(`The run ${id} of ${spot.id} isn't in its list: ${why instanceof Error ? why.message : String(why)}`)
    }
  }
}
