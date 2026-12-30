import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { SelfHostedServer } from '../../src/self-hosted/self-hosted-server.ts'
import { type Person, request } from '../../src/testing/person.ts'
import type { House } from './house.ts'
import { linesIn, missed } from './missed.ts'

/** A server folder on this machine alone, which starts again as after a crash. */
export class SelfHostedHouse implements House {
  origin = ''
  private readonly temp = mkdtempSync(join(tmpdir(), 'openspot-self-hosted-'))
  private readonly data = join(this.temp, 'data')
  private readonly more = join(this.temp, 'more.toml')
  private readonly server: SelfHostedServer

  constructor(folder: string, env: Record<string, string> = {}) {
    this.server = new SelfHostedServer(folder, { listen: 'localhost:0', out: join(this.temp, 'out'), data: this.data, more: [this.more], env: { ...process.env, ...env }, log: 'ignore' })
  }

  async start(toml: string, away = 0): Promise<void> {
    await this.crash()
    if (away) missed(this.data, away)
    writeFileSync(this.more, toml)
    this.origin = `http://localhost:${await this.server.start()}`
  }

  async run(spot: string, who: Person, ...lines: string[]): Promise<[number, string]> {
    const answer = await fetch(request('POST', `${this.origin}/spots/${spot}`, `${lines.join('\n')}\n`, who))
    return [answer.status, await answer.text()]
  }

  call(path: string, given?: Parameters<House['call']>[1]): ReturnType<House['call']> {
    return fetch(`${this.origin}${path}`, given)
  }

  lines(): number {
    return linesIn(this.data)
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
