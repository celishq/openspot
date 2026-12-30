import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { SelfHostedServer } from '../../src/self-hosted/self-hosted-server.ts'
import { membersOf, type Person, request } from '../../src/testing/person.ts'

/** The server of a fixture on this machine alone, with each of `people` as a member, whose data stays when it starts again. */
export class SelfHostedHouse {
  origin = ''
  private readonly temp = mkdtempSync(join(tmpdir(), 'openspot-self-hosted-'))
  private readonly server: SelfHostedServer

  constructor(fixture: string, people: Record<string, Person>, env: Record<string, string> = {}) {
    const more = join(this.temp, 'more.toml')
    writeFileSync(more, `${membersOf(people)}[roles.member]\nmembers = ${JSON.stringify(Object.keys(people))}\n`)
    const folder = fileURLToPath(new URL(fixture, new URL('../', import.meta.url)))
    this.server = new SelfHostedServer(folder, { listen: 'localhost:0', out: join(this.temp, 'out'), data: join(this.temp, 'data'), more: [more], env: { ...process.env, ...env }, log: 'ignore' })
  }

  async start(): Promise<void> {
    this.origin = `http://localhost:${await this.server.start()}`
  }

  /** The text that `who` gets for `lines` sent to `spot`. */
  async run(spot: string, who: Person, ...lines: string[]): Promise<string> {
    return (await fetch(request('POST', `${this.origin}/spots/${spot}`, `${lines.join('\n')}\n`, who))).text()
  }

  /** Ends its process at once, as a crash does. */
  crash(): Promise<void> {
    return this.server.stop('SIGKILL')
  }

  async stop(): Promise<void> {
    await this.crash()
    rmSync(this.temp, { recursive: true, force: true })
  }
}
