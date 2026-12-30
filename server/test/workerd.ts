import { type ChildProcess, spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import type { Readable } from 'node:stream'
import { type BuildOptions, build } from 'esbuild'
import { writeWorker } from '../src/build/worker.ts'
import { type Person, request } from '../src/testing/person.ts'

const { default: program } = createRequire(import.meta.url)('workerd') as { default: string }

/** A server folder in `workerd` alone, with no Cloudflare, whose data stays on disk when it restarts. */
export class Workerd {
  /** The folder that holds its config, its bundle `index.js` and its data. */
  private readonly home = mkdtempSync(join(tmpdir(), 'openspot-workerd-'))
  private readonly data = join(this.home, 'data')
  origin = ''
  /** What it wrote to stderr. */
  said = ''
  private child?: ChildProcess

  /** Bundles the server in `folder`, with `toml` over its `server.toml`. */
  async build(folder: string, toml: string, options: BuildOptions = {}): Promise<void> {
    mkdirSync(this.data, { recursive: true })
    const more = join(this.home, 'more.toml')
    writeFileSync(more, toml)
    writeWorker(folder, join(this.home, 'source'), [more])
    await build({ entryPoints: [join(this.home, 'source/index.ts')], bundle: true, format: 'esm', target: 'es2022', external: ['cloudflare:*', 'node:*'], outfile: join(this.home, 'index.js'), ...options })
  }

  /** Starts it, or starts it again, with `config` as its file `name`, where a `.capnp` keeps data on its disk `data`; throws what it said when it ends instead. */
  async start(name: string, config: string): Promise<void> {
    await this.kill()
    writeFileSync(join(this.home, name), config)
    const kept = name.endsWith('.capnp') ? ['--directory-path', `data=${this.data}`] : ['--data-dir', this.data]
    const child = spawn(program, ['serve', join(this.home, name), '--experimental', ...kept, '--socket-addr', 'http=localhost:0', '--control-fd=3'], { stdio: ['ignore', 'ignore', 'pipe', 'pipe'] })
    this.child = child
    child.stderr?.on('data', (chunk) => {
      this.said += chunk
    })
    const listening = once(child.stdio[3] as Readable, 'data').then(([line]) => JSON.parse(String(line).split('\n')[0]).port as number)
    const port = await Promise.race([listening, once(child, 'close').then(() => undefined)])
    if (port === undefined) throw new Error(`workerd ended before it listened: ${this.said}`)
    this.origin = `http://localhost:${port}`
  }

  /** The text that `who` gets for `lines` sent to `spot`. */
  async run(spot: string, who: Person, ...lines: string[]): Promise<string> {
    return (await fetch(request('POST', `${this.origin}/spots/${spot}`, `${lines.join('\n')}\n`, who))).text()
  }

  /** Ends its process at once, as a crash does. */
  async kill(): Promise<void> {
    if (!this.child || this.child.exitCode !== null || this.child.signalCode !== null) return
    this.child.kill('SIGKILL')
    await once(this.child, 'exit')
  }

  async stop(): Promise<void> {
    await this.kill()
    rmSync(this.home, { recursive: true, force: true })
  }
}
