import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { build } from 'esbuild'
import { convertV4MiniflareOptions, Miniflare, Response } from 'miniflare'
import { ServerFolder } from '../../src/build/server-folder.ts'
import { type Person, request } from '../../src/testing/person.ts'
import type { House } from './house.ts'
import { linesIn, missed } from './missed.ts'

/** A server folder in the runtime of Cloudflare on this computer, whose jobs and objects stay on disk when it restarts, with a Stripe of its own. */
export class CloudflareHouse implements House {
  readonly refunds: { body: string; key: string | null }[] = []
  isStripeDown = false
  private readonly folder: string
  private readonly env: Record<string, string>
  private readonly temp = mkdtempSync(join(tmpdir(), 'openspot-house-'))
  private readonly data = join(this.temp, 'data')
  private runtime?: Miniflare
  private count = 0

  constructor(folder: string, env: Record<string, string> = {}) {
    this.folder = folder
    this.env = env
  }

  /** Starts the server, or starts it again, with `toml` over its `server.toml`, on `port` when one is given. A cron trigger wakes it, as after a deploy. */
  async start(toml: string, away = 0, port = 0): Promise<void> {
    await this.runtime?.dispose()
    if (away) missed(this.data, away)
    const more = join(this.temp, 'more.toml')
    writeFileSync(more, toml)
    const out = join(this.temp, `worker-${this.count++}`)
    new ServerFolder(this.folder, [more]).writeWorker(out)
    const { outputFiles } = await build({ entryPoints: [join(out, 'index.ts')], bundle: true, format: 'esm', target: 'es2022', external: ['cloudflare:*', 'node:*'], write: false })
    this.runtime = new Miniflare({ ...convertV4MiniflareOptions({
      name: 'house',
      modules: true,
      script: outputFiles[0].text,
      compatibilityDate: '2026-06-01',
      host: 'localhost',
      port,
      bindings: { ...this.env, STRIPE_KEY: 'key', LOG_TO: 'stdout', SERVER_URL: `http://localhost:${port || 8792}` },
      durableObjects: { ACCOUNTS: { className: 'KnownAccount', useSQLite: true }, JOB_RECORDS: { className: 'JobRecords', useSQLite: true }, RUNS: { className: 'AutomaticRuns', useSQLite: true } },
      workflows: { JOBS: { name: 'jobs', className: 'Job' } },
      ratelimits: { LIMIT: { namespace_id: '1', simple: { limit: 5, period: 60 } } },
      outboundService: async (asked: { method: string; url: string; headers: Headers; text: () => Promise<string> }) => {
        if (new URL(asked.url).hostname === '127.0.0.1') return this.local({ method: asked.method, url: asked.url, headers: asked.headers, text: () => asked.text() })
        if (!asked.url.endsWith('/refunds')) return Response.json({ amount: 8000 })
        this.refunds.push({ body: await asked.text(), key: asked.headers.get('idempotency-key') })
        return this.isStripeDown ? new Response('', { status: 503 }) : Response.json({ status: 'succeeded' })
      },
    } as never), resourcePersistencePath: this.data })
    await this.runtime.ready
    await (await this.runtime.getWorker()).scheduled({ cron: '*/5 * * * *' })
  }

  /** What another program on this computer answers. */
  private async local({ method, url, headers, text }: { method: string; url: string; headers: Headers; text: () => Promise<string> }): Promise<Response> {
    const sent = Object.fromEntries([...headers].filter(([name]) => ['content-type', 'x-amz-copy-source'].includes(name)))
    const answer = await fetch(url, { method, headers: sent, ...(['GET', 'HEAD'].includes(method) ? {} : { body: await text() }) })
    return new Response(answer.status === 204 || method === 'HEAD' ? null : await answer.arrayBuffer(), { status: answer.status, headers: Object.fromEntries(answer.headers) })
  }

  async call(path: string, given?: Parameters<House['call']>[1]): ReturnType<House['call']> {
    if (!this.runtime) throw new Error('The house is closed.')
    return (await this.runtime.dispatchFetch(`http://localhost:8792${path}`, given)) as never
  }

  lines(): number {
    return linesIn(this.data)
  }

  async run(spot: string, who: Person, ...lines: string[]): Promise<[number, string]> {
    return this.send(request('POST', `/spots/${spot}`, `${lines.join('\n')}\n`, who))
  }

  /** The status and the text that the request `signed` gets, which stays unread, so it can be sent again. */
  async send(signed: Request): Promise<[number, string]> {
    const answer = await this.runtime?.dispatchFetch(signed.url, { method: 'POST', headers: Object.fromEntries(signed.headers), body: await signed.clone().text() })
    return [answer?.status ?? 0, (await answer?.text()) ?? '']
  }

  async stop(): Promise<void> {
    await this.runtime?.dispose()
    rmSync(this.temp, { recursive: true, force: true })
  }
}
