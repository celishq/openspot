import { Refusal, refusalOf } from './refusal.ts'
import { MEMBER } from './access/member-header.ts'
import { armAll } from './automatic/spot-runs.ts'
import { answerWebhook, webhookOf } from './automatic/webhook.ts'
import { signedCaller } from './access/signed-caller.ts'
import { bodyWithin } from './body.ts'
import { channels } from './channels/web-door.ts'
import { Call } from './spots/call.ts'
import { errorOf, type Field, fieldsOf, frameOf } from './frame/lines.ts'
import { Buckets } from './files/buckets.ts'
import { uploadLink } from './files/upload-link.ts'
import { Entities, type Soon } from './entities/entities.ts'
import type { Env } from './env.ts'
import { ServerSheets } from './sheets/server-sheets.ts'
import type { ServerBuild } from './server-build.ts'
import { SpotServer } from './spot-server.ts'
import { PARTS, SEARCH } from './spots/spot-toml.ts'
import { pageFor } from './page/page-assets.ts'

const BODY_LIMIT = 65_536

const refusal = (status: number, error: string) => new Refusal(error, status).answer()

/** What the `spot.toml` of a spot that isn't open says more, so the app signs its calls to `host`. */
const isInParts = (fields: Field[]) => fields.some(({ key, value }) => key === `input.${PARTS}` && value === 'true')

/** A body with the frame `first`, then the one that replaces it once `last` has come. */
const framesOf = (first: string, last: Promise<string>) => new ReadableStream<Uint8Array>({
  async start(body) {
    const write = (text: string) => body.enqueue(new TextEncoder().encode(text))
    write(`${first}\n---\n`)
    write(await last)
    body.close()
  },
})

const authorizing = (host: string) => `\n[uses.network]\n${JSON.stringify(host)} = { why = "Runs this spot as you.", authorize = true }\n`

/**
 * The server that `build` makes. `POST /spots/<id>` runs one word, with the call's lines as the body, at most
 * 64 KB, and the frame's lines as the answer. `GET /spots` lists the spots as items, and names the member who signed in its header, and `GET /spots/<id>/spot.toml` gives the `spot.toml`
 * of one. A spot that no role of the caller names answers 404, as if it weren't there, and a word of one they see, 403. A signature that
 * doesn't hold answers 401, except for what is open to anyone. An error with a numeric `status` that a spot throws answers that status.
 * `/spots/<id>/webhook` takes any call of a service with no signature of ours, for a spot that hears it.
 * `POST /spots/<id>/files` gives a member the link that takes a file straight to the bucket of the spot, before the action that gets it.
 * A call under `/channels` goes to the web door of the channels, and `GET /` gives the page that runs the spots in a browser.
 * Its first call, or a cron trigger, sets the clocks of the spots that run by themselves.
 */
export function server(build: ServerBuild) {
  let isArmed = false

  /** Sets the clock of each spot that runs at set times. */
  async function arm(env: Env): Promise<void> {
    isArmed = true
    try {
      await armAll(build, env)
    } catch (error) {
      isArmed = false
      console.error(`The schedules didn't start: ${error instanceof Error ? error.message : String(error)}`)
    }
  }

  async function answer(sent: Request, env: Env, wait: (work: Promise<unknown>) => void): Promise<Response> {
    const { pathname } = new URL(sent.url)
    const page = pageFor(sent, new Buckets(build.config.files, env).origins)
    if (page) return page
    const [, area, ...parts] = pathname.split('/')
    if (area === 'channels') return channels(sent, env, parts.filter(Boolean))
    const at = new SpotServer(build, env, wait)
    const hooked = webhookOf(pathname, at)
    if (hooked) return answerWebhook(at, hooked, sent, wait)
    const text = (body: BodyInit, more?: Record<string, string>) => new Response(body, { headers: { 'content-type': 'text/plain; charset=utf-8', ...more } })
    const [, id, file] = /^\/spots(?:\/([^/]+)(\/spot\.toml|\/files)?)?$/.exec(pathname) ?? []
    const isRead = sent.method === 'GET' && (pathname === '/spots' || file === '/spot.toml')
    const isCall = sent.method === 'POST' && id !== undefined && file !== '/spot.toml'
    if (!isRead && !isCall) return refusal(404, `Nothing answers ${sent.method} ${pathname}.`)
    const read = isCall ? await bodyWithin(sent, BODY_LIMIT) : undefined
    if (isCall && !read) return refusal(413, `The body is over ${BODY_LIMIT / 1024} KB.`)
    const request = read ? new Request(sent.url, { method: sent.method, headers: sent.headers, body: read }) : sent
    const { access, spots } = at
    const { caller, signed, fault } = await signedCaller(request, at)
    const call = new Call(at, caller, request.headers.get('cf-connecting-ip') ?? 'unknown')
    const entities = new Entities(call, signed ?? crypto.randomUUID())
    const entity = id === undefined ? undefined : entities.of(id)
    if (entity) {
      if (isRead) return text(entities.toml(entity) + (new Entities(new Call(at, access.caller()), '').of(entity.name) ? '' : authorizing(new URL(at.originOf(request)).host)))
      if (file === '/files') return refusal(404, 'Send this file from the spot that takes it.')
      return request.text().then((body) => { const fields = fieldsOf(body); return answered((soon) => entities.answer(entity, fields, soon), text, fault, isInParts(fields)) })
    }
    if (id === undefined) {
      const named = entities.seen.map(({ name: item, facts: { title, detail, icon } }) => ({ item, title, detail, icon, 'data.searched': true }))
      const listed = Object.values(spots).filter((spot) => access.sees(caller, spot.id) && !entities.holds(spot))
      return fault ? fault.answer() : text(frameOf([{ frame: '' }, ...named, ...listed.map(({ id: item, facts: { title, detail, icon, sizes, isSearched } }) => ({ item, title, detail, icon, 'data.sizes': sizes?.join(','), 'data.searched': (isSearched && access.allows(caller, item, { action: SEARCH })) || undefined }))]), caller.name === undefined ? {} : { [MEMBER]: encodeURIComponent(caller.name) })
    }
    if (!Object.hasOwn(spots, id) || !access.sees(caller, id)) return (fault ?? new Refusal(`This server has no spot ${id}.`, 404)).answer()
    const spot = spots[id]
    if (isRead) return text(access.isOpen(id) ? spot.facts.toml : spot.facts.toml + authorizing(new URL(at.originOf(request)).host))
    if (file === '/files') return fault ? fault.answer() : uploadLink(at, caller, spot, await request.text())
    const fields = fieldsOf(await request.text())
    const word = fields.find((field) => field.key === 'arg')?.value
    if (!word) return refusal(400, 'The body names no word. Start it with arg=, such as arg=show.')
    return answered(async (soon) => {
      const guest = await entities.guests(fields, soon)
      if (guest !== undefined) return guest
      const input = spot.inputs(word, fields)
      return entities.joined(frameOf((await new ServerSheets(at, caller, spot).answer(word, input)) ?? await call.run(spot, input, { call: signed ?? crypto.randomUUID(), action: word }, fields)))
    }, text, fault, isInParts(fields))
  }

  /** The frame that `run` gives as the answer of a call, or why it gave none: with the `fault` of the signature when the caller may not. With `inParts`, a frame that comes before the last one is sent at once. */
  async function answered(run: (soon?: Soon) => Promise<string>, text: (body: BodyInit) => Response, fault: Refusal | undefined, inParts: boolean): Promise<Response> {
    try {
      if (!inParts) return text(await run())
      let soon: Soon = () => undefined
      const early = new Promise<string>((resolve) => { soon = resolve })
      const whole = run((frame) => soon(frame))
      const first = await Promise.race([whole.then((frame) => ({ frame, isWhole: true })), early.then((frame) => ({ frame, isWhole: false }))])
      return text(first.isWhole ? first.frame : framesOf(first.frame, whole.catch(errorOf)))
    } catch (error) {
      const why = refusalOf(error)
      return why ? ((why.status === 403 && fault) || why).answer() : text(errorOf(error))
    }
  }

  return {
    async fetch(request: Request, env: Env, context?: Pick<ExecutionContext, 'waitUntil'>): Promise<Response> {
      if (!isArmed) context?.waitUntil(arm(env))
      try {
        return await answer(request, env, (work) => context?.waitUntil(work))
      } catch (error) {
        const why = refusalOf(error)
        if (why) return why.answer()
        throw error
      }
    },
    /** Sets the clocks of the spots, which a cron trigger asks for, so a deploy needs no visitor. */
    async scheduled(_: unknown, env: Env): Promise<void> {
      await arm(env)
    },
  }
}
