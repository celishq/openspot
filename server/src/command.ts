#!/usr/bin/env node
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { parseArgs } from 'node:util'
import { ServerFolder } from './build/server-folder.ts'
import { WranglerToml } from './build/wrangler-toml.ts'
import { textOf } from './config.ts'
import { BucketRules } from './files/bucket-rules.ts'
import { Buckets } from './files/buckets.ts'
import { SelfHostedServer } from './self-hosted/self-hosted-server.ts'

const USAGE = `Usage: openspot-server build
         Writes the Worker of the server in this folder to .temp/. Under wrangler dev, server.local.toml goes over server.toml.
       openspot-server wrangler
         Writes wrangler.toml, or adds what the spots in this folder need and it lacks. It changes no other line.
       openspot-server files [--from <origin>]
         Lets each bucket of [files] take files from the page of the server, at url of server.toml or <origin>, and has it delete what no spot keeps after a day. It changes no other rule. The keys of a bucket come from the environment and .env.
       openspot-server start [--listen <host>:<port>]
         Runs the server in this folder on this machine, with no Cloudflare, at localhost:8787. It keeps its data in data/, and reads its variables from the environment and .env.`

/** What a person gives a command. */
type Given = { listen?: string; from?: string }

/** The option that each command takes, if it takes one. */
const OPTIONS: Record<string, keyof Given> = { start: 'listen', files: 'from' }

const folder = process.cwd()
const wranglerToml = join(folder, 'wrangler.toml')

const readVariables = () => existsSync(join(folder, '.env')) && process.loadEnvFile(join(folder, '.env'))

const COMMANDS: Record<string, (given: Given) => Promise<void> | void> = {
  build: () => {
    const server = new ServerFolder(folder, process.env.WRANGLER_COMMAND === 'dev' ? [join(folder, 'server.local.toml')] : [])
    const lacks = existsSync(wranglerToml) ? new WranglerToml(readFileSync(wranglerToml, 'utf8')).lacks(server) : []
    if (lacks.length) throw new Error(`wrangler.toml lacks ${lacks.map(({ name }) => name).join(', ')}. To add what it needs, run:\n\n  npx openspot-server wrangler\n`)
    server.writeWorker(join(folder, '.temp'))
    for (const note of server.notes) console.error(note)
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
  files: async ({ from }) => {
    readVariables()
    const { config: { url, files } } = new ServerFolder(folder)
    const address = from ?? (url && textOf(url, process.env))
    const buckets = new Buckets(files, process.env)
    if (!buckets.names.length) throw new Error('server.toml names no bucket. Add one to [files], such as receipts = { env = "RECEIPTS" }.')
    if (!address || !URL.canParse(address)) throw new Error('Which address do people open the server at? Run npx openspot-server files --from https://spots.example.com, or set url in server.toml.')
    for (const name of buckets.names) {
      const added = await new BucketRules(buckets.named(name)).add(new URL(address).origin)
      console.log(added.length ? `The bucket ${name} is ready: ${added.join(', and ')}.` : `The bucket ${name} was ready already.`)
    }
  },
  start: async ({ listen }) => {
    readVariables()
    const server = new SelfHostedServer(folder, { listen })
    for (const signal of ['SIGINT', 'SIGTERM'] as const) process.on(signal, () => server.stop())
    const port = await server.start()
    if (port !== undefined) console.error(`The server listens at ${(listen ?? 'localhost').replace(/:\d+$/, '')}:${port}.`)
    await server.ended()
  },
}

function asked(): { name: string; given: Given } | undefined {
  try {
    const { values: given, positionals: [name, ...rest] } = parseArgs({ options: { listen: { type: 'string' }, from: { type: 'string' } }, allowPositionals: true })
    return !rest.length && Object.hasOwn(COMMANDS, name ?? '') && Object.keys(given).every((option) => option === OPTIONS[name]) ? { name, given } : undefined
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
  await COMMANDS[command.name](command.given)
} catch (error) {
  console.error(error instanceof Error ? error.message : error)
  process.exit(1)
}
