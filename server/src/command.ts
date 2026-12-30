#!/usr/bin/env node
import { existsSync } from 'node:fs'
import { join } from 'node:path'
import { parseArgs } from 'node:util'
import { ServerFolder } from './build/server-folder.ts'
import { SelfHostedServer } from './self-hosted/self-hosted-server.ts'

const USAGE = `Usage: openspot-server build
         Writes the Worker of the server in this folder to .temp/. Under wrangler dev, server.local.toml goes over server.toml.
       openspot-server start [--listen <host>:<port>]
         Runs the server in this folder on this machine, with no Cloudflare, at localhost:8787. It keeps its data in data/, and reads its variables from the environment and .env.`

const folder = process.cwd()

const COMMANDS: Record<string, (listen?: string) => Promise<void> | void> = {
  build: () => {
    new ServerFolder(folder, process.env.WRANGLER_COMMAND === 'dev' ? [join(folder, 'server.local.toml')] : []).writeWorker(join(folder, '.temp'))
  },
  start: async (listen) => {
    if (existsSync(join(folder, '.env'))) process.loadEnvFile(join(folder, '.env'))
    const server = new SelfHostedServer(folder, { listen })
    for (const signal of ['SIGINT', 'SIGTERM'] as const) process.on(signal, () => server.stop())
    const port = await server.start()
    if (port !== undefined) console.error(`The server listens at ${(listen ?? 'localhost').replace(/:\d+$/, '')}:${port}.`)
    await server.ended()
  },
}

function asked(): { name: string; listen?: string } | undefined {
  try {
    const { values: { listen }, positionals: [name, ...rest] } = parseArgs({ options: { listen: { type: 'string' } }, allowPositionals: true })
    return !rest.length && Object.hasOwn(COMMANDS, name ?? '') && (listen === undefined || name === 'start') ? { name, listen } : undefined
  } catch {
    return undefined
  }
}

const command = asked()
if (!command) {
  console.error(USAGE)
  process.exit(64)
}
try {
  await COMMANDS[command.name](command.listen)
} catch (error) {
  console.error(error instanceof Error ? error.message : error)
  process.exit(1)
}
