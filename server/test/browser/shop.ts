import { mkdtempSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { ServerFolder } from '../../src/build/server-folder.ts'
import { Site, type Worker } from './site.ts'

const folder = fileURLToPath(new URL('../fixture/shop', import.meta.url))

/** The shop's server, with a Stripe that gives each order $40 and keeps each refund. */
export class Shop extends Site {
  readonly refunds: string[] = []
  private readonly temp = mkdtempSync(join(tmpdir(), 'openspot-shop-'))
  private count = 0

  constructor() {
    super({ STRIPE_KEY: 'key', LOG_TO: 'stdout', ACCOUNTS: { idFromName: (id: string) => id, get: () => ({ holds: async () => true, takes: async () => true }) }, JOB_RECORDS: { idFromName: (id: string) => id, get: () => ({ waiting: async () => [], recent: async () => [] }) } })
    const real = globalThis.fetch
    globalThis.fetch = async (url, init) => {
      if (!String(url).startsWith('https://api.stripe.com/')) return real(url, init)
      if (init?.body) this.refunds.push(String(init.body))
      return Response.json(String(url).endsWith('/refunds') ? { status: 'succeeded' } : { amount: 4000 })
    }
  }

  /** Serves the shop with `lines` as its `[members]`, each of the role support, as a deploy of a changed server.toml does. */
  async deploy(...lines: string[]): Promise<void> {
    const members = join(this.temp, 'members.toml')
    writeFileSync(members, `[members]\n${lines.join('\n')}\n[roles.support]\nmembers = [${lines.map((line) => JSON.stringify(line.split(' = ')[0])).join(', ')}]\n`)
    this.worker = ((await import(new ServerFolder(folder, [members]).writeWorker(join(this.temp, `worker-${this.count++}`)))) as { default: Worker }).default
  }
}
