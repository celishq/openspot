#!/usr/bin/env node
import { join } from 'node:path'
import { writeWorker } from './folder/worker.ts'

const [command, ...rest] = process.argv.slice(2)
if (command !== 'build' || rest.length) {
  console.error('Usage: openspot-server build\nWrites the Worker of the server in this folder to .temp/. Under wrangler dev, server.local.toml goes over server.toml.')
  process.exit(64)
}
const folder = process.cwd()
try {
  writeWorker(folder, join(folder, '.temp'), process.env.WRANGLER_COMMAND === 'dev' ? [join(folder, 'server.local.toml')] : [])
} catch (error) {
  console.error(error instanceof Error ? error.message : error)
  process.exit(1)
}
