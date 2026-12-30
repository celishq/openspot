import { Refusal, refusalOf } from './refusal.ts'
import { MEMBER } from './access/member-header.ts'
import { armAll, SpotRuns } from './automatic/spot-runs.ts'
import { answerWebhook, webhookOf } from './automatic/webhook.ts'
import type { Caller } from './access/access.ts'
import { signedCaller } from './access/signed-caller.ts'
import { bodyWithin } from './body.ts'
import { channels } from './channels/web-door.ts'
import { Call } from './spots/call.ts'
import { errorOf, fieldsOf, frameOf } from './frame/lines.ts'
import type { Env } from './env.ts'
import type { Block } from './jobs/job-sheet.ts'
import { SpotJobs } from './jobs/spot-jobs.ts'
import type { ServerBuild } from './server-build.ts'
import { SpotServer } from './spot-server.ts'
import type { Spot } from './spots/spot.ts'
import { SEARCH } from './spots/spot-toml.ts'
import { pageFor } from './page/files.ts'

const BODY_LIMIT = 65_536

const refusal = (status: number, error: string) => new Refusal(error, status).answer()

/** What the `spot.toml` of a spot that isn't open says more, so the app signs its calls to `host`. */
const authorizing = (host: string) => `\n[uses.network]\n${JSON.stringify(host)} = { why = "Runs this spot as you.", authorize = true }\n`

/**
 * The server that `build` makes. `POST /spots/<id>` runs one word, with the call's lines as the body, at most
 * 64 KB, and the frame's lines as the answer. `GET /spots` lists the spots as items, and names the member who signed in its header, and `GET /spots/<id>/spot.toml` gives the `spot.toml`
 * of one. A spot that no role of the caller names answers 404, as if it weren't there, and a word of one they see, 403. A signature that
 * doesn't hold answers 401, except for what is open to anyone. An error with a numeric `status` that a spot throws answers that status.
 * `/spots/<id>/webhook` takes any call of a service with no signature of ours, for a spot that hears it.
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

  /** What the server itself answers on the sheets of the jobs and of the automatic runs of `spot`; none for a word of the spot. */
  async function ofServer(at: SpotServer, caller: Caller, spot: Spot, word: string, input: Record<string, unknown>): Promise<Block[] | undefined> {
    const runs = new SpotRuns(at, caller, spot)
    const jobs = spot.jobs.length ? await new SpotJobs(at, caller, spot).answer(word, input) : undefined
    if (!jobs || input['openspot.route']) return jobs ?? runs.answer(word, input)
    const hasJobs = jobs.length > 1
    return hasJobs ? [...jobs, ...(await runs.recent())] : ((await runs.answer(word, input)) ?? jobs)
  }

  async function answer(sent: Request, env: Env, wait: (work: Promise<unknown>) => void): Promise<Response> {
    const { pathname } = new URL(sent.url)
    const page = pageFor(sent)
    if (page) return page
    const [, area, ...parts] = pathname.split('/')
    if (area === 'channels') return channels(sent, env, parts.filter(Boolean))
    const at = new SpotServer(build, env, wait)
    const hooked = webhookOf(pathname, at)
    if (hooked) return answerWebhook(at, hooked, sent, wait)
    const text = (body: string, more?: Record<string, string>) => new Response(body, { headers: { 'content-type': 'text/plain; charset=utf-8', ...more } })
    const [, id, file] = /^\/spots(?:\/([^/]+)(\/spot\.toml)?)?$/.exec(pathname) ?? []
    const isRead = sent.method === 'GET' && (pathname === '/spots' || file !== undefined)
    const isCall = sent.method === 'POST' && id !== undefined && file === undefined
    if (!isRead && !isCall) return refusal(404, `Nothing answers ${sent.method} ${pathname}.`)
    const read = isCall ? await bodyWithin(sent, BODY_LIMIT) : undefined
    if (isCall && !read) return refusal(413, `The body is over ${BODY_LIMIT / 1024} KB.`)
    const request = read ? new Request(sent.url, { method: sent.method, headers: sent.headers, body: read }) : sent
    const { access, spots } = at
    const { caller, signed, fault } = await signedCaller(request, at)
    if (id === undefined) {
      const listed = Object.values(spots).filter((spot) => access.sees(caller, spot.id))
      return fault ? fault.answer() : text(frameOf([{ frame: '' }, ...listed.map(({ id: item, facts: { title, detail, icon, sizes, isSearched } }) => ({ item, title, detail, icon, 'data.sizes': sizes?.join(','), 'data.searched': (isSearched && access.allows(caller, item, { action: SEARCH })) || undefined }))]), caller.name === undefined ? {} : { [MEMBER]: encodeURIComponent(caller.name) })
    }
    if (!Object.hasOwn(spots, id) || !access.sees(caller, id)) return (fault ?? new Refusal(`This server has no spot ${id}.`, 404)).answer()
    const spot = spots[id]
    if (isRead) return text(access.isOpen(id) ? spot.facts.toml : spot.facts.toml + authorizing(new URL(at.originOf(request)).host))
    const fields = fieldsOf(await request.text())
    const word = fields.find((field) => field.key === 'arg')?.value
    if (!word) return refusal(400, 'The body names no word. Start it with arg=, such as arg=show.')
    const call = new Call(at, caller, request.headers.get('cf-connecting-ip') ?? 'unknown')
    try {
      const input = spot.inputs(word, fields)
      return text(frameOf((await ofServer(at, caller, spot, word, input)) ?? await call.run(spot, input, { call: signed ?? crypto.randomUUID(), action: word }, fields)))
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
