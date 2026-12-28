import { type Signer, verifiedSigner } from './nostr/http.ts'
import { Refusal, refusalOf } from './refusal.ts'
import type { Caller } from './access/access.ts'
import { channels } from './channels/web-door.ts'
import { Call } from './spots/call.ts'
import type { Config } from './config.ts'
import { errorOf, fieldsOf, frameOf } from './frame/lines.ts'
import type { Env } from './env.ts'
import { SpotJobs } from './jobs/spot-jobs.ts'
import { SpotServer } from './spot-server.ts'
import type { Served } from './spots/spot.ts'
import { pageAt } from './page/files.ts'

const BODY_LIMIT = 65_536

const refusal = (status: number, error: string) => new Refusal(error, status).answer()

/** What the `spot.toml` of a spot that isn't open says more, so the app signs its calls to `host`. */
const authorizing = (host: string) => `\n[uses.network]\n${JSON.stringify(host)} = { why = "Runs this spot as you.", authorize = true }\n`

/** Whether the key of `signer` is the newest of their account; true for a signer with no account. */
async function isNewest({ account }: Signer, env: Env): Promise<boolean> {
  return account === undefined || (await env.ACCOUNTS.get(env.ACCOUNTS.idFromName(account.id)).holds(account.keys))
}

/**
 * A server of the spots of `served` by their ids, open as `config` says. `POST /spots/<id>` runs one word, with the call's lines as the body, at most
 * 64 KB, and the frame's lines as the answer. `GET /spots` lists the spots as items, and `GET /spots/<id>/spot.toml` gives the `spot.toml`
 * of one. A spot that no role of the caller names answers 404, as if it weren't there, and a word of one they see, 403. A signature that
 * doesn't hold answers 401, except for what is open to anyone. An error with a numeric `status` that a spot throws answers that status.
 * A call under `/channels` goes to the web door of the channels, and `GET /` gives the page that runs the spots in a browser.
 */
export function server(config: Config, served: Record<string, Served>) {
  /** The caller of `request`, with the id of what they signed, and why their signature doesn't hold when it doesn't: then they are anyone. */
  async function callerOf(request: Request, at: SpotServer): Promise<{ caller: Caller; signed?: string; fault?: Refusal }> {
    const { access, env } = at
    if (!request.headers.has('authorization')) return { caller: access.caller() }
    try {
      const signer = await verifiedSigner(request, { origin: at.originOf(request) })
      const caller = access.caller(signer)
      if (caller.name === undefined || (await isNewest(signer, env))) return { caller, signed: signer.id }
      return { caller: access.caller(), fault: new Refusal('The account replaced this key.', 403, 'replaced') }
    } catch (error) {
      if (error instanceof Refusal) return { caller: access.caller(), fault: new Refusal(error.message, 401) }
      throw error
    }
  }

  async function answer(request: Request, env: Env, wait: (work: Promise<unknown>) => void): Promise<Response> {
    const { pathname } = new URL(request.url)
    const page = request.method === 'GET' ? pageAt(pathname) : undefined
    if (page) return page
    const [, area, ...parts] = pathname.split('/')
    if (area === 'channels') return channels(request, env, parts.filter(Boolean))
    const text = (body: string) => new Response(body, { headers: { 'content-type': 'text/plain; charset=utf-8' } })
    const [, id, file] = /^\/spots(?:\/([^/]+)(\/spot\.toml)?)?$/.exec(pathname) ?? []
    const isRead = request.method === 'GET' && (pathname === '/spots' || file !== undefined)
    const isCall = request.method === 'POST' && id !== undefined && file === undefined
    if (!isRead && !isCall) return refusal(404, `Nothing answers ${request.method} ${pathname}.`)
    const at = new SpotServer(config, served, env, wait)
    const { access, spots } = at
    const { caller, signed, fault } = await callerOf(request, at)
    if (id === undefined) {
      const listed = Object.values(spots).filter((spot) => access.sees(caller, spot.id))
      return fault ? fault.answer() : text(frameOf([{ frame: '' }, ...listed.map(({ id: item, facts: { title, detail, icon } }) => ({ item, title, detail, icon }))]))
    }
    if (!Object.hasOwn(spots, id) || !access.sees(caller, id)) return (fault ?? new Refusal(`This server has no spot ${id}.`, 404)).answer()
    const spot = spots[id]
    if (isRead) return text(access.isOpen(id) ? spot.facts.toml : spot.facts.toml + authorizing(new URL(at.originOf(request)).host))
    const body = await request.text()
    if (new TextEncoder().encode(body).length > BODY_LIMIT) return refusal(413, `The body is over ${BODY_LIMIT / 1024} KB.`)
    const fields = fieldsOf(body)
    const word = fields.find((field) => field.key === 'arg')?.value
    if (!word) return refusal(400, 'The body names no word. Start it with arg=, such as arg=show.')
    const call = new Call(at, caller, request.headers.get('cf-connecting-ip') ?? 'unknown')
    try {
      const input = spot.inputs(word, fields)
      const ofJob = spot.jobs.length ? await new SpotJobs(at, caller, spot).answer(word, input) : undefined
      return text(frameOf(ofJob ?? await call.run(spot, word, input, { id: signed ?? crypto.randomUUID(), fields })))
    } catch (error) {
      const why = refusalOf(error)
      return why ? ((why.status === 403 && fault) || why).answer() : text(errorOf(error))
    }
  }

  return {
    async fetch(request: Request, env: Env, context?: Pick<ExecutionContext, 'waitUntil'>): Promise<Response> {
      try {
        return await answer(request, env, (work) => context?.waitUntil(work))
      } catch (error) {
        const why = refusalOf(error)
        if (why) return why.answer()
        throw error
      }
    },
  }
}
