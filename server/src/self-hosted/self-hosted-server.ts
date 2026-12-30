import { type ChildProcess, spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { join } from 'node:path'
import type { Readable } from 'node:stream'
import { serverOf, writeWorker } from '../build/worker.ts'
import { selfHostedConfig } from './self-hosted-config.ts'

/** What a server on a machine of your own takes: the address it listens at, the folders of its build and its data, the files over its `server.toml`, its variables, and where its log goes. */
export type SelfHosting = { listen?: string; out?: string; data?: string; more?: string[]; env?: NodeJS.ProcessEnv; log?: 'inherit' | 'ignore' }

/** The program `workerd` and the bundler, which only a self-hosted server needs, so the package leaves them to whoever installs it. */
async function tools(): Promise<{ workerd: string; build: typeof import('esbuild').build }> {
  try {
    const { default: workerd } = createRequire(import.meta.url)('workerd') as { default: string }
    return { workerd, build: (await import('esbuild')).build }
  } catch (error) {
    throw new Error('A server on your own machine needs two more packages. Run npm install workerd esbuild.', { cause: error })
  }
}

/** A server folder that runs on this machine in `workerd`, with no Cloudflare. */
export class SelfHostedServer {
  private readonly folder: string
  private readonly given: Required<SelfHosting>
  private child?: ChildProcess

  constructor(folder: string, { listen = 'localhost:8787', out = join(folder, '.temp'), data = join(folder, 'data'), more = [], env = process.env, log = 'inherit' }: SelfHosting = {}) {
    this.folder = folder
    this.given = { listen, out, data, more, env, log }
  }

  /** Builds the server and starts it, and gives the port it listens at; throws what `workerd` said when it ends instead. */
  async start(): Promise<number> {
    const { listen, out, data, more, env, log } = this.given
    const { workerd, build } = await tools()
    writeWorker(this.folder, out, more)
    await build({
      entryPoints: [join(out, 'index.ts')], outfile: join(out, 'index.js'), bundle: true, format: 'esm', platform: 'node', target: 'es2022', conditions: ['workerd'], external: ['cloudflare:*'],
      banner: { js: "import { createRequire } from 'node:module'; const require = createRequire('file:///');" }, logLevel: 'error',
    })
    mkdirSync(data, { recursive: true })
    const config = join(out, 'config.capnp')
    writeFileSync(config, selfHostedConfig(serverOf(this.folder, more).config, env), { mode: 0o600 })
    const child = spawn(workerd, ['serve', config, '--experimental', '--directory-path', `data=${data}`, '--socket-addr', `http=${listen}`, '--control-fd=3'], { stdio: ['ignore', log, 'pipe', 'pipe'], env })
    this.child = child
    let said = ''
    let isListening = false
    child.stderr?.on('data', (chunk) => {
      if (!isListening) said += chunk
      else process.stderr.write(chunk)
    })
    const listening = once(child.stdio[3] as Readable, 'data').then(([line]) => JSON.parse(String(line).split('\n')[0]).port as number)
    const port = await Promise.race([listening, once(child, 'close').then(() => undefined)])
    rmSync(config)
    if (port === undefined) throw new Error(`workerd ended before it listened: ${said}`)
    isListening = true
    process.stderr.write(said)
    return port
  }

  /** The code that its process ends with, once it does. */
  async ended(): Promise<number> {
    if (this.child && !this.hasEnded) await once(this.child, 'exit')
    return this.child?.exitCode ?? 0
  }

  /** Ends it once each call it runs is done, or at once with `SIGKILL`, as a crash does. */
  async stop(signal: 'SIGTERM' | 'SIGKILL' = 'SIGTERM'): Promise<void> {
    if (!this.hasEnded) this.child?.kill(signal)
    await this.ended()
  }

  private get hasEnded(): boolean {
    return !this.child || this.child.exitCode !== null || this.child.signalCode !== null
  }
}
