#!/usr/bin/env node
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { parseArgs } from 'node:util'
import { ServerFolder } from './build/server-folder.ts'
import { WranglerToml } from './build/wrangler-toml.ts'
import { SelfHostedServer } from './self-hosted/self-hosted-server.ts'

const USAGE = `Usage: openspot-server build
         Writes the Worker of the server in this folder to .temp/. Under wrangler dev, server.local.toml goes over server.toml.
       openspot-server wrangler
         Writes wrangler.toml, or adds what the spots in this folder need and it lacks. It changes no other line.
       openspot-server start [--listen <host>:<port>]
         Runs the server in this folder on this machine, with no Cloudflare, at localhost:8787. It keeps its data in data/, and reads its variables from the environment and .env.`

const folder = process.cwd()
const wranglerToml = join(folder, 'wrangler.toml')

const COMMANDS: Record<string, (listen?: string) => Promise<void> | void> = {
  build: () => {
    const server = new ServerFolder(folder, process.env.WRANGLER_COMMAND === 'dev' ? [join(folder, 'server.local.toml')] : [])
    const lacks = existsSync(wranglerToml) ? new WranglerToml(readFileSync(wranglerToml, 'utf8')).lacks(server) : []
    if (lacks.length) throw new Error(`wrangler.toml lacks ${lacks.map(({ name }) => name).join(', ')}. To add what it needs, run:\n\n  npx openspot-server wrangler\n`)
    server.writeWorker(join(folder, '.temp'))
  },
  wrangler: () => {
    const server = new ServerFolder(folder)
    const isNew = !existsSync(wranglerToml)
    if (isNew && ['wrangler.json', 'wrangler.jsonc'].some((name) => existsSync(join(folder, name)))) throw new Error('This server has a wrangler.json, and this command writes only wrangler.toml.')
    const before = isNew ? WranglerToml.named(basename(folder)) : new WranglerToml(readFileSync(wranglerToml, 'utf8'))
    const after = before.completed(server)
    if (isNew || after.text !== before.text) writeFileSync(wranglerToml, after.text)
    const added = before.lacks(server).filter(({ lines }) => lines !== undefined).map(({ name }) => name)
    console.log(isNew ? 'Wrote wrangler.toml.' : added.length ? `Added to wrangler.toml: ${added.join(', ')}.` : 'wrangler.toml has all that the command can add.')
    const left = after.lacks(server)
    if (left.length) throw new Error(left.map(({ how }) => how).join('\n'))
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
