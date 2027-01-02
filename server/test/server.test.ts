import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { afterAll, afterEach, describe, expect, it, vi } from 'vitest'
import { ServerFolder } from '../src/build/server-folder.ts'
import type { Config } from '../src/config.ts'
import type { Env } from '../src/env.ts'
import { server } from '../src/server.ts'
import type { Handlers, SpotFacts } from '../src/spots/spot.ts'
import type { SpotEnv } from '../src/spots/spot-env.ts'

const fixture = fileURLToPath(new URL('fixture/', import.meta.url))
const citiesSpot = fileURLToPath(new URL('fixture/cities.spot', import.meta.url))
const temp = mkdtempSync(join(tmpdir(), 'openspot-api-'))
const vectors: { now: number; body: string; frame: string }[] = readFileSync(join(fixture, 'cities.jsonl'), 'utf8').trim().split('\n').map((line) => JSON.parse(line))

type Worker = ReturnType<typeof server>

const post = (worker: Worker, path: string, body: string, env: Partial<Parameters<Worker['fetch']>[1]> = {}) =>
  worker.fetch(new Request(`http://localhost:8792${path}`, { method: 'POST', body }), env as Env)

const OPEN = { members: {}, roles: { anyone: { members: [], can: ['*'] } }, settings: {} }

function echo(handlers: Handlers, facts: Partial<SpotFacts> = {}, settings: Config['settings'] = {}): Worker {
  return server({ config: { ...OPEN, settings }, served: { echo: { handlers, inputs: Object.fromEntries(Object.keys(handlers).map((name) => [name, {}])), settings: {}, bindings: {}, toml: '', title: 'Echo', ...facts } } })
}

const ANYONE = '[roles.anyone]\ncan = ["cities"]\n'

/** A server's folder of Cities, its `spot.toml` changed by `change`, with `toml` as its `server.toml`. */
function folder(change: (toml: string) => string = (toml) => toml, toml = ANYONE): string {
  const made = mkdtempSync(join(temp, 'server-'))
  const spot = join(made, 'spots/cities.spot')
  cpSync(citiesSpot, spot, { recursive: true })
  writeFileSync(join(spot, 'spot.toml'), change(readFileSync(join(spot, 'spot.toml'), 'utf8')))
  writeFileSync(join(made, 'server.toml'), toml)
  return made
}

let count = 0
const write = (made: string, more?: string[]) => new ServerFolder(made, more).writeWorker(join(temp, `worker-${count++}`))
const load = async (made: string) => ((await import(write(made))) as { default: Worker }).default

afterEach(() => {
  vi.useRealTimers()
  vi.unstubAllGlobals()
})
afterAll(() => rmSync(temp, { recursive: true, force: true }))

describe('the calls that the app answers for Cities', () => {
  it('get the same frames from the worker built of Cities', async () => {
    const built = await load(folder())
    vi.useFakeTimers({ toFake: ['Date'] })
    for (const { now, body, frame } of vectors) {
      vi.setSystemTime(now)
      const answer = await post(built, '/spots/cities', body)
      expect(answer.status).toBe(200)
      expect(answer.headers.get('content-type')).toBe('text/plain; charset=utf-8')
      expect(await answer.text(), body).toBe(frame)
    }
  })
})

describe('a call', () => {
  it('gives each input by its type, and an env with no variable of the server', async () => {
    const worker = echo({ go: (input, env) => JSON.stringify([input, Object.keys(env)]) }, {
      inputs: { go: { n: { type: 'number', required: true }, on: { type: 'bool', required: false }, tags: { type: '[text]', required: false }, files: { type: '[file]', required: true } } },
    })
    const answer = await post(worker, '/spots/echo', 'arg=go\ninput.n=4\ninput.on=true\ninput.tags=a\ninput.other=b\\\\c\\nd\ninput.more=1\ninput.more=2\nsetting.step=2\n')
    expect(JSON.parse(await answer.text())).toEqual([{ n: 4, on: true, tags: ['a'], files: [], other: 'b\\c\nd', more: ['1', '2'] }, ['call', 'caller', 'limit', 'settings', 'setting']])
  })

  it('refuses an input that is missing or not of its type, before the spot runs', async () => {
    const go = vi.fn(() => 'ran')
    const inputs = { go: {
      amount: { type: 'number', required: true }, order: { type: 'text', required: true }, on: { type: 'bool' }, day: { type: 'date' }, size: { type: 'choice', options: ['s', 'm'] }, counts: { type: '[number]' },
    } }
    const worker = echo({ go }, { inputs, title: 'Echo' })
    const ask = async (more: string) => {
      const answer = await post(worker, '/spots/echo', `arg=go\n${more}`)
      return [answer.status, answer.status === 200 ? await answer.text() : ((await answer.json()) as { error: string }).error]
    }
    expect(await ask('input.order=1\n')).toEqual([400, 'go needs amount.'])
    expect(await ask('input.order=1\ninput.amount=\n')).toEqual([400, 'go needs amount.'])
    expect(await ask('input.order=\ninput.amount=1\n')).toEqual([400, 'go needs order.'])
    const given = 'input.order=1\ninput.amount=5\n'
    expect(await ask('input.order=1\ninput.amount=abc\n')).toEqual([400, 'amount must be a number.'])
    expect(await ask('input.order=1\ninput.amount=Infinity\n')).toEqual([400, 'amount must be a number.'])
    expect(await ask(`${given}input.on=maybe\n`)).toEqual([400, 'on must be true or false.'])
    expect(await ask(`${given}input.day=soon\n`)).toEqual([400, 'day must be a date, such as 2026-11-22 or 2026-11-22T09:00:00Z.'])
    expect(await ask(`${given}input.size=xl\n`)).toEqual([400, 'size must be one of: s, m.'])
    expect(await ask(`${given}input.counts=1\ninput.counts=x\n`)).toEqual([400, 'counts must be a number.'])
    expect(go).not.toHaveBeenCalled()
    expect(await ask(`${given}input.on=false\ninput.day=2026-11-22\ninput.size=m\ninput.counts=1\n`)).toEqual([200, 'ran'])
  })

  it('refuses a required input given only in parts, which an attachment alone may have', async () => {
    const go = vi.fn(() => 'ran')
    const worker = echo({ go }, { inputs: { go: { amount: { type: 'number', required: true }, page: { type: 'attachment', required: true } } } })
    const parts = await post(worker, '/spots/echo', 'arg=go\ninput.amount.x=1\ninput.page.url=https://a.test\n')
    expect([parts.status, await parts.json()]).toEqual([400, { error: 'go needs amount.' }])
    expect(go).not.toHaveBeenCalled()
    expect((await post(worker, '/spots/echo', 'arg=go\ninput.amount=1\ninput.page.url=https://a.test\n')).status).toBe(200)
  })

  it('refuses a function that the spot declares as no action, and runs the words and events that a spot hears', async () => {
    const [helper, heard] = [vi.fn(() => 'ran'), vi.fn(() => 'ran')]
    const worker = echo({ helper, show: heard, press: heard, 'openspot.sheet.text': heard }, { inputs: {} })
    const answer = await post(worker, '/spots/echo', 'arg=helper\n')
    expect([answer.status, await answer.json()]).toEqual([404, { error: 'echo has no action helper.' }])
    expect(helper).not.toHaveBeenCalled()
    for (const word of ['show', 'press', 'openspot.sheet.text']) expect(await (await post(worker, '/spots/echo', `arg=${word}\n`)).text()).toBe('ran')
  })

  it('reads no more of a body than 64 KB, before it checks who signed', async () => {
    let read = 0
    const body = new ReadableStream({ pull: (stream) => { if (read >= 1_048_576) return stream.close(); read += 16_384; stream.enqueue(new Uint8Array(16_384).fill(97)) } }, { highWaterMark: 0 })
    const request = new Request('http://localhost:8792/spots/echo', { method: 'POST', body, headers: { authorization: 'Nostr nope' }, duplex: 'half' } as RequestInit)
    const answer = await echo({ show: () => 'item=a\n' }).fetch(request, {} as Env)
    expect([answer.status, await answer.json()]).toEqual([413, { error: 'The body is over 64 KB.' }])
    expect(read).toBeLessThanOrEqual(65_536 + 2 * 16_384)
  })

  it('leaves out of the log each input that the spot calls private, and each secret', async () => {
    const spy = vi.spyOn(console, 'log').mockImplementation(() => {})
    const inputs = { go: { order: { type: 'text' }, contact: { type: 'text', private: true }, page: { type: 'attachment', private: true }, token: { type: 'secret' } } }
    const worker = echo({ go: ({ contact }) => `item=${contact}\n` }, { inputs })
    const answer = await post(worker, '/spots/echo', 'arg=go\ninput.order=7\ninput.contact=ana@example.com\ninput.page.url=https://a.test\ninput.token=abcdefgh\n')
    expect(await answer.text()).toBe('item=ana@example.com\n')
    expect(spy.mock.calls.map(([line]) => JSON.parse(line).inputs)).toEqual([{ order: '7' }])
    spy.mockRestore()
  })

  it('gives an input that is not sent its default, and checks what one spot passes to another', async () => {
    const inputs = { go: { n: { type: 'number', default: 2 } }, add: { n: { type: 'number', required: true } } }
    const add = vi.fn(({ n }: Record<string, unknown>) => ({ n }))
    const worker = server({ config: OPEN, served: {
      echo: { handlers: { go: ({ n }) => String(n), pass: (_, env) => (env.other as { add: (input: object) => unknown }).add({ n: Number.NaN }) }, inputs: { ...inputs, pass: {} }, settings: {}, bindings: { other: 'other' }, toml: '', title: 'Echo' },
      other: { handlers: { add }, inputs, settings: {}, bindings: {}, toml: '', title: 'Other' },
    } })
    expect(await (await post(worker, '/spots/echo', 'arg=go\n')).text()).toBe('2')
    const passed = await post(worker, '/spots/echo', 'arg=pass\n')
    expect([passed.status, await passed.json()]).toEqual([400, { error: 'n must be a number.' }])
    expect(add).not.toHaveBeenCalled()
  })

  it("gives a spot its settings: the server's over the caller's over the default, and a secret only by setting.get", async () => {
    const read = (_: unknown, env: SpotEnv) => env.setting.get('key')
    const declared = { step: { type: 'number', default: 1 }, city: { type: 'text', default: 'Oslo' }, repo: { type: 'text' }, key: { type: 'secret' } }
    const worker = echo({ all: (_, env) => JSON.stringify(env.settings), key: read }, { settings: declared }, { echo: { repo: 'ours', key: { env: 'KEY' } } })
    const body = 'arg=all\nsetting.step=2\nsetting.repo=theirs\nsetting.key=theirs\nsetting.other=x\n'
    expect(JSON.parse(await (await post(worker, '/spots/echo', body)).text())).toEqual({ step: 2, city: 'Oslo', repo: 'ours' })
    expect(await (await post(worker, '/spots/echo', 'arg=key\nsetting.key=theirs\n', { KEY: 'ours', OTHER: 'x' } as never)).text()).toBe('ours')
    expect(await (await post(worker, '/spots/echo', 'arg=key\nsetting.key=theirs\n')).text()).toBe('error=This server has no KEY.\n')
  })

  it('answers an object as its outputs, and a failure as its error', async () => {
    const worker = echo({
      sum: async () => ({ sum: 6, none: null, tags: ['a', 'b'] }),
      fail: () => {
        throw new Error('The disk\nis full')
      },
    })
    expect(await (await post(worker, '/spots/echo', 'arg=sum\n')).text()).toBe('out=\nsum=6\ntags=a\ntags=b\n')
    const failed = await post(worker, '/spots/echo', 'arg=fail\n')
    expect([failed.status, await failed.text()]).toEqual([200, 'error=The disk\\nis full\n'])
  })

  it('answers an error that carries a numeric status as that status and its message as JSON', async () => {
    const worker = echo({
      busy: () => {
        throw Object.assign(new Error('Wait a minute.'), { status: 429 })
      },
      odd: () => {
        throw Object.assign(new Error('Odd.'), { status: '429' })
      },
    })
    const busy = await post(worker, '/spots/echo', 'arg=busy\n')
    expect([busy.status, await busy.json()]).toEqual([429, { error: 'Wait a minute.' }])
    const odd = await post(worker, '/spots/echo', 'arg=odd\n')
    expect([odd.status, await odd.text()]).toEqual([200, 'error=Odd.\n'])
  })

  it('answers nothing for a word the spot has no function for', async () => {
    const worker = echo({})
    for (const word of ['press', 'toString', '__proto__']) expect(await (await post(worker, '/spots/echo', `arg=${word}\n`)).text()).toBe('')
  })

  it('names a spot that a search asks, but not to a person who may only approve there', async () => {
    const spot = { handlers: {}, inputs: { pay: {} }, settings: {}, bindings: {}, toml: '', title: 'Orders', isSearched: true }
    const listed = async (can: string) => (await server({ config: { members: {}, roles: { anyone: { members: [], can: [can] } }, settings: {} } as never, served: { orders: spot } }).fetch(new Request('https://spots.test/spots'), {} as never)).text()
    expect(await listed('orders')).toContain('data.searched=true')
    expect(await listed('orders.pay')).not.toContain('data.searched')
  })

  it('logs who searched a spot, but not for what, also when that fails', async () => {
    const spy = vi.spyOn(console, 'log').mockImplementation(() => {})
    const worker = echo({ search: ({ 'openspot.query': query }) => { if (query === 'maria@example.com') return `item=${query}\n`; throw new Error(`No ${query}.`) } })
    for (const query of ['maria@example.com', 'jonas@example.com']) await post(worker, '/spots/echo', `arg=search\ninput.openspot.query=${query}\n`)
    expect(spy.mock.calls.map(([line]) => JSON.parse(line)).map(({ action, inputs, status, error }) => [action, inputs, status, error])).toEqual([['search', {}, 'done', undefined], ['search', {}, 'failed', undefined]])
    expect(JSON.stringify(spy.mock.calls)).not.toContain('example.com')
    spy.mockRestore()
  })

  it('writes each sheet that an answer carries as one value, a whole frame', async () => {
    const worker = echo({ show: () => [{ frame: '', sheet: [[{ frame: 'week' }, { item: 'a', title: 'A\nB' }], [{ frame: 'month' }]] }, { item: 'now' }] })
    expect(await (await post(worker, '/spots/echo', 'arg=show\n')).text()).toBe('frame=\nsheet=frame=week\\n\\nitem=a\\ntitle=A\\\\nB\\n\nsheet=frame=month\\n\n\nitem=now\n')
  })

  it('is refused with a reason when its spot, its word or its method is missing, or its body is over 64 KB', async () => {
    const worker = echo({ show: () => 'item=a\n' })
    const refusals: [Response, number, string][] = [
      [await post(worker, '/spots/nope', 'arg=show\n'), 404, 'This server has no spot nope.'],
      [await post(worker, '/spots/toString', 'arg=show\n'), 404, 'This server has no spot toString.'],
      [await post(worker, '/spots/echo', 'input.a=1\n'), 400, 'The body names no word. Start it with arg=, such as arg=show.'],
      [await post(worker, '/spots/echo', `arg=show\ninput.a=${'x'.repeat(65_536)}\n`), 413, 'The body is over 64 KB.'],
      [await worker.fetch(new Request('http://localhost:8792/spots/echo'), {} as never), 404, 'Nothing answers GET /spots/echo.'],
      [await post(worker, '/spots', ''), 404, 'Nothing answers POST /spots.'],
    ]
    for (const [answer, status, error] of refusals) {
      expect(answer.status).toBe(status)
      expect(await answer.json()).toEqual({ error })
    }
  })
})

describe('the list of spots', () => {
  const get = (worker: Worker, path: string) => worker.fetch(new Request(`http://localhost:8792${path}`), {} as never)

  it('names each spot with its title, detail and icon, and gives the spot.toml of an open one as it is', async () => {
    const worker = await load(folder())

    const list = await get(worker, '/spots')
    const toml = await get(worker, '/spots/cities/spot.toml')

    expect(list.status).toBe(200)
    expect(await list.text()).toBe('frame=\n\nitem=cities\ntitle=Cities\ndetail=The time around the world\nicon=globe\ndata.searched=true\n')
    expect(toml.status).toBe(200)
    expect(await toml.text()).toBe(readFileSync(join(citiesSpot, 'spot.toml'), 'utf8'))
    expect((await get(worker, '/spots/nope/spot.toml')).status).toBe(404)
  })
})

describe('the build', () => {
  const refused = (change: (toml: string) => string, toml?: string) => expect(() => write(folder(change, toml)))
  const same = (toml: string) => toml

  it('refuses a spot that uses more than the network, and names the use', () => {
    refused((toml) => `${toml}\n[uses]\nclipboard = "Copies the time."\nnetwork = "Reads the time."\n`).toThrow('uses clipboard')
    refused((toml) => `${toml}\n[actions.shot]\nuses = { screen = "Takes a picture." }\n`).toThrow('uses screen')
  })

  it('refuses a spot with its own uses that is not open to anyone, since the server writes its [uses.network] itself', () => {
    refused((toml) => `${toml}\n[uses]\nnetwork = "Reads the time."\n`, '').toThrow('Remove its uses')
  })

  it('refuses a spot that loads more rows and leaves their search to the page', () => {
    refused((toml) => toml.replace('[on]\n', '[on]\n"openspot.sheet.more" = true\n')).toThrow('Add "openspot.sheet.text" = true to [on]')
    refused((toml) => toml.replace('[on]\n', '[on]\n"openspot.sheet.more" = true\n"openspot.sheet.text" = true\n')).not.toThrow()
  })

  it('keeps the words that a spot hears by itself out of the spot.toml it serves, so a Mac never runs them too', async () => {
    const original = readFileSync(join(citiesSpot, 'spot.toml'), 'utf8')
    const get = async (change: (toml: string) => string) => (await (await load(folder(change))).fetch(new Request('http://localhost:8792/spots/cities/spot.toml'), {} as never)).text()
    expect(await get((toml) => toml.replace('[on]\n', '[on]\nschedule = ["0 2 * * *"]\n'))).toBe(original)
    expect(await get((toml) => toml.replace('[on]\n', '[on]\nschedule = [\n  "0 2 * * *",\n  "0 4 * * *",\n]\n'))).toBe(original)
    refused((toml) => toml.replace(/\[on\]\n[^[]*/, 'on = { schedule = ["0 2 * * *"] }\n')).toThrow()
  })

  it('refuses a webhook that is anything but true', () => {
    refused((toml) => toml.replace('[on]\n', '[on]\nwebhook = "signed"\n')).toThrow('webhook of [on] takes true')
    refused((toml) => toml.replace('[on]\n', '[on]\nwebhook = true\n')).not.toThrow()
  })

  it('refuses a schedule that is no cron or never comes, and an action named as a word that a spot hears by itself', () => {
    const on = (lines: string) => (toml: string) => toml.replace('[on]\n', `[on]\nschedule = ${lines}\n`)
    refused(on('["2 am"]')).toThrow('2 am is no line of cron')
    refused(on('["0 0 30 2 *"]')).toThrow('the schedule 0 0 30 2 * never comes.')
    refused(on('"0 2 * * *"')).not.toThrow()
    refused((toml) => `${toml}\n[actions.webhook]\n`).toThrow("an action can't be named webhook")
  })

  it('refuses a binding of a spot that is not there, or named as something env holds', () => {
    refused((toml) => `${toml}\n[bindings]\nclock = { spot = "clock" }\n`).toThrow('the binding clock names no spot of this server')
    refused((toml) => `${toml}\n[bindings]\ncaller = { spot = "cities" }\n`).toThrow("a binding can't be named caller")
  })

  it('refuses the former key public, and a main that is no JavaScript file', () => {
    refused((toml) => `public = true\n${toml}`).toThrow('public is no key')
    refused((toml) => toml.replace('cities.js', 'cities.sh')).toThrow('main is a .js file')
  })

  const settings = '\n[settings]\nzone = "text"\nkey = { type = "secret", title = "Key" }\n\n[settings.repo]\ntype = "text"\ntitle = "Repo"\n'
  const given = `${ANYONE}[settings.cities]\nkey = { env = "KEY" }\nrepo = "ours"\n`

  it("keeps the settings that the server gives out of the spot.toml it serves, and leaves the person's own", async () => {
    const worker = await load(folder((toml) => toml + settings, given))
    const toml = await (await worker.fetch(new Request('http://localhost:8792/spots/cities/spot.toml'), {} as never)).text()
    expect(toml).toBe(`${readFileSync(join(citiesSpot, 'spot.toml'), 'utf8')}\n[settings]\nzone = "text"\n`)
  })

  it('serves a spot whose every setting is the server\'s as if it had none', async () => {
    const original = readFileSync(join(citiesSpot, 'spot.toml'), 'utf8')
    const get = async (add: string) => (await (await load(folder((toml) => toml + add, `${ANYONE}[settings.cities]\nkey = { env = "KEY" }\n`))).fetch(new Request('http://localhost:8792/spots/cities/spot.toml'), {} as never)).text()
    expect(await get('\n[settings]\nkey = { type = "secret" }\n')).toBe(original)
    expect(await get('\n[settings.key]\ntype = "secret"\n')).toBe(original)
    expect(await get('\n[settings]\nkey = { type = "secret" }\n[events.ring]\nat = "text"\n')).toBe(`${original}\n[events.ring]\nat = "text"\n`)
  })

  it('refuses a secret with no variable or written in the file, and a setting the spot does not have', () => {
    const add = (toml: string) => toml + settings
    refused(add).toThrow('cities needs the secret key. Give it in [settings.cities].')
    refused(add, `${ANYONE}[settings.cities]\nkey = "x"\n`).toThrow('key of cities is a secret. Name the variable that holds it, such as { env = "KEY" }.')
    refused(add, `${given}color = "red"\n`).toThrow('cities has no such setting')
    refused(add, `${given}[settings.city]\n`).toThrow('[settings] takes cities, and got city.')
  })

  it('refuses a binding to a database that server.toml does not name, or to a spot and a database at once', () => {
    const bound = (binding: string) => (toml: string) => `${toml}\n[bindings]\nshop = { ${binding} }\n`
    refused(bound('database = "shop"')).toThrow("the binding shop names the database shop, which [databases] of server.toml doesn't.")
    refused(bound('database = "shop", spot = "cities"'), `${ANYONE}[databases]\nshop = { env = "SHOP" }\n`).toThrow('the binding shop names two things. Make it two.')
  })

  it('refuses an action that takes a file unless one bucket of server.toml gets it', () => {
    const take = (bindings: string) => (toml: string) => `${toml}\n${bindings}[actions.attach]\ntitle = "Attach"\ninputs.receipt = "file"\n`
    const toml = `${ANYONE}[files]\nreceipts = { env = "RECEIPTS" }\nexports = { env = "EXPORTS" }\n`
    refused(take('')).toThrow('attach takes a file, and no bucket gets it.')
    refused(take('[bindings]\nreceipts = { files = "receipts" }\n')).toThrow("the binding receipts names the bucket receipts, which [files] of server.toml doesn't.")
    refused(take('[bindings]\nreceipts = { files = "receipts" }\nexports = { files = "exports" }\n'), toml).toThrow('attach takes a file, so bind one bucket, and not 2.')
  })

  it('serves a spot that no role opens to no one', async () => {
    const worker = await load(folder(same, ''))
    expect(await (await worker.fetch(new Request('http://localhost:8792/spots'), {} as never)).text()).toBe('frame=\n')
    expect((await post(worker, '/spots/cities', 'arg=show\n')).status).toBe(404)
  })

  it('refuses a code that is no letters, and one that two actions share with nothing to tell their numbers apart', () => {
    const coded = (one: string, two: string) => refused((toml) => `${toml}\n[actions.bid]\n${one}\n[actions.share]\n${two}\n`)
    coded('code = "B2"', '').toThrow('code of bid takes letters, such as "BC", and got B2.')
    coded('code = "BC"\ninputs.value = "number"', 'code = "bc"\ninputs.value = { type = "number", pattern = "^0" }').toThrow('bid and share have one code.')
    coded('code = "BC"\ninputs.value = { type = "number", pattern = "^[1-9]" }', 'code = "BC"\ninputs.value = { type = "number", pattern = "^0" }').not.toThrow()
  })

  it('notes each thing that a spot takes and server.toml does not name, and builds', () => {
    const takes = (toml: string) => `${toml}\n[actions.orders]\ntakes = ["customer"]\noffers = ["facts"]\n[actions.refund]\ntakes = ["customer", "image", "csv"]\noffers = ["actions"]\ninputs.customer = "text"\n`
    const made = folder(takes)
    expect(new ServerFolder(made).notes).toEqual(['server.toml names no customer, so nothing shows of cities.orders, cities.refund. Add [entities.customer] with its key, such as key = "email".'])
    expect(() => write(made)).not.toThrow()
    expect(new ServerFolder(folder(takes, `${ANYONE}[entities.customer]\nkey = "email"\nopen = "cities"\n`)).notes).toEqual([])
    expect(new ServerFolder(folder(takes, `${ANYONE}[entities.customer]\nkey = "email"\n`)).notes).toEqual(['[entities.customer] has no open, so no row leads to the page of a customer. Name the spot that prints it, such as open = "customers".'])
  })

  it('refuses a server.toml with a key, a member or a grant that does not fit, and names it', () => {
    const id = 'a'.repeat(64)
    const faults: [string, string][] = [
      ['[role.owner]\ncan = ["*"]\n', 'the file takes url, members, roles, settings, databases, files, entities, timezone, log, and got role.'],
      ['[members]\nana = "ana"\n', 'the member ana is not an account id'],
      ['[roles.owner]\nmembers = ["ana"]\ncan = ["*"]\n', 'the role owner names ana'],
      ['[roles.owner]\nmembers = "ana"\n', 'members of owner is not a list of texts'],
      [`[members]\nana = "${id}"\n[roles.anyone]\nmembers = ["ana"]\n`, '[roles.anyone] takes can, and got members.'],
      ['url = "spots.example.com"\n', 'url takes an address'],
      ['[databases]\nshop = "postgres://ana:secret@localhost/shop"\n', 'the database shop is not { env = "NAME" }. Its address holds a password, so keep it in a variable.'],
      ['[databases]\nshop = { env = "SHOP", default = "x" }\n', 'the database shop takes env, and got default.'],
      ['timezone = "Berlin"\n', 'timezone takes the name of a time zone, such as Europe/Berlin, and got Berlin.'],
      ['[roles.night]\nmembers = ["spot:city"]\n', 'the role night names spot:city, and this server has no such spot.'],
      [`[members]\n"spot:cities" = "${id}"\n`, 'no member can be named spot:cities, which names a spot.'],
      ['[roles.night]\ncan = ["cities.schedule"]\n', 'cities has no action schedule'],
      ['[roles.anyone]\ncan = ["cities.schedule"]\n', 'would show its automatic runs to everybody'],
      ['[entities.file]\nkey = "email"\n', '[entities.file] has the name of a kind of value that an action takes. Rename it.'],
      ['[log]\nto = "file:/var/log/spots"\n', 'to of [log] takes stdout or an https address, and got file:/var/log/spots.'],
      ['[log]\nto = { env = "LOG_TO", default = "disk" }\n', 'got disk'],
      ['[roles.anyone]\ncan = ["city"]\n', 'has no spot city'],
      ['[roles.anyone]\ncan = ["cities.fly"]\n', 'cities has no action fly'],
      ['[roles.anyone]\ncan = ["cities through city"]\n', 'has no spot city'],
      ['[roles.anyone]\ncan = ["cities through cities"]\n', 'cities has no binding to cities'],
    ]
    for (const [toml, why] of faults) refused(same, toml).toThrow(why)
  })

  it('reads the tables of a second file over server.toml, and skips one that is not there', () => {
    const made = folder(same, '[members]\n[roles.owner]\nmembers = []\ncan = ["cities"]\n')
    const local = join(made, 'local.toml')
    writeFileSync(local, `[members]\nme = "${'b'.repeat(64)}"\n[roles.owner]\nmembers = ["me"]\n`)
    const text = readFileSync(write(made, [local, join(made, 'nope.toml')]), 'utf8')
    expect(text).toContain(`"roles":{"owner":{"members":["me"],"can":["cities"]}}`)
  })
})

it('hands a call under /channels to the web door', async () => {
  const worker = server({ config: { members: {}, roles: {}, settings: {} }, served: {} })
  expect((await worker.fetch(new Request('http://localhost:8792/channels'), {} as Env)).status).toBe(404)
  expect((await worker.fetch(new Request('http://localhost:8792/channels/nothing'), {} as Env)).status).toBe(404)
})
