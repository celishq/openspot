import { type ChildProcess, spawn } from 'node:child_process'
import { once } from 'node:events'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { join } from 'node:path'
import type { Readable } from 'node:stream'
import { ServerFolder } from '../build/server-folder.ts'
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
  private isStopped = false

  constructor(folder: string, { listen = 'localhost:8787', out = join(folder, '.temp'), data = join(folder, 'data'), more = [], env = process.env, log = 'inherit' }: SelfHosting = {}) {
    this.folder = folder
    this.given = { listen, out, data, more, env, log }
  }

  /** Builds the server and starts it, and gives the port it listens at, or none when `stop` came first; throws what `workerd` said when it ends instead. */
  async start(): Promise<number | undefined> {
    this.isStopped = false
    try {
      await this.build()
      if (this.isStopped) return undefined
      const port = await this.listen()
      await this.wake(port)
      return port
    } catch (error) {
      if (this.isStopped) return undefined
      throw error
    }
  }

  /** Waits until its process ends; throws when nobody stopped it. */
  async ended(): Promise<void> {
    await this.exit()
    if (this.child && !this.isStopped) throw new Error(`The server stopped by itself: workerd ended with ${this.child.signalCode ?? `code ${this.child.exitCode}`}.`)
  }

  /** Ends it once each call it runs is done, or at once with `SIGKILL`, as a crash does. */
  async stop(signal: 'SIGTERM' | 'SIGKILL' = 'SIGTERM'): Promise<void> {
    this.isStopped = true
    if (!this.hasExited) this.child?.kill(signal)
    await this.exit()
  }

  private async build(): Promise<void> {
    const { out, data, more, env } = this.given
    const { build } = await tools()
    const server = new ServerFolder(this.folder, more)
    server.writeWorker(out)
    for (const note of server.notes) console.error(note)
    await build({
      entryPoints: [join(out, 'index.ts')], outfile: join(out, 'index.js'), bundle: true, format: 'esm', platform: 'node', target: 'es2022', conditions: ['workerd'], external: ['cloudflare:*'],
      banner: { js: "import { createRequire } from 'node:module'; const require = createRequire('file:///');" }, logLevel: 'error',
    })
    mkdirSync(data, { recursive: true })
    if (!this.isStopped) writeFileSync(this.config, selfHostedConfig(server.config, env), { mode: 0o600 })
  }

  /** Makes a first call, since a server sets the clocks of its spots when it gets one. */
  private async wake(port: number): Promise<void> {
    const host = this.given.listen.replace(/:\d+$/, '')
    try {
      await (await fetch(`http://${host === '*' ? 'localhost' : host}:${port}/spots`)).body?.cancel()
    } catch (error) {
      console.error(`The server didn't answer its first call: ${error instanceof Error ? error.message : String(error)}. Its schedules start at the next one.`)
    }
  }

  private async listen(): Promise<number> {
    const { listen, data, env, log } = this.given
    const { workerd } = await tools()
    const child = spawn(workerd, ['serve', this.config, '--experimental', '--directory-path', `data=${data}`, '--socket-addr', `http=${listen}`, '--control-fd=3'], { stdio: ['ignore', log, 'pipe', 'pipe'], env })
    this.child = child
    let said = ''
    let isListening = false
    child.stderr?.on('data', (chunk) => {
      if (!isListening) said += chunk
      else process.stderr.write(chunk)
    })
    const listening = once(child.stdio[3] as Readable, 'data').then(([line]) => JSON.parse(String(line).split('\n')[0]).port as number)
    const port = await Promise.race([listening, once(child, 'close').then(() => undefined)])
    rmSync(this.config)
    if (port === undefined) throw new Error(`workerd ended before it listened: ${said}`)
    isListening = true
    process.stderr.write(said)
    return port
  }

  private async exit(): Promise<void> {
    if (this.child && !this.hasExited) await once(this.child, 'exit')
  }

  private get config(): string {
    return join(this.given.out, 'config.capnp')
  }

  private get hasExited(): boolean {
    return !this.child || this.child.exitCode !== null || this.child.signalCode !== null
  }
}
