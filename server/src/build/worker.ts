import { mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { extname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { Access } from '../access/access.ts'
import type { Config } from '../config.ts'
import { configOf, tomlOf } from './server-toml.ts'
import { SpotFolder } from './spot-folder.ts'

/** The path of a module of this package, as its source or as its build, whichever runs. */
const moduleOf = (name: string) => fileURLToPath(new URL(`../${name}${extname(import.meta.url)}`, import.meta.url))

const [source, inbox, account, records, job, postgres] = ['server', 'channels/inbox', 'access/known-account', 'jobs/job-records', 'jobs/job', 'databases/postgres'].map(moduleOf)

/** What the `server.toml` of `folder` says, with each file of `more` that exists over it, and the spots of its `spots/` by their ids. */
export function serverOf(folder: string, more: string[] = []): { config: Config; spots: Record<string, SpotFolder> } {
  const names = readdirSync(join(folder, 'spots')).filter((name) => name.endsWith('.spot')).sort()
  const spots = Object.fromEntries(names.map((name) => new SpotFolder(join(folder, 'spots', name))).map((spot) => [spot.id, spot]))
  return { config: configOf(tomlOf([join(folder, 'server.toml'), ...more]), spots), spots }
}

/**
 * Writes the worker that serves the folder `server`, its `spots/` as its `server.toml` says, into `out`, and returns its path; each file
 * of `more` that exists goes over `server.toml`. `index.ts` beside it, the Worker's main, adds the Durable Objects and the workflow of the jobs. The driver
 * of the databases is there only for a server that has one, since it needs `nodejs_compat`.
 */
export function writeWorker(folder: string, out: string, more: string[] = []): string {
  const { config, spots } = serverOf(folder, more)
  const databases = Object.keys(config.databases ?? {})
  const access = new Access(config)
  const served = Object.values(spots).map((spot, index) => ({
    id: spot.id,
    file: `spot${index}`,
    main: spot.main,
    facts: spot.facts(Object.keys(config.settings[spot.id]), Object.keys(spots), databases, access.isOpen(spot.id)),
  }))
  rmSync(out, { recursive: true, force: true })
  mkdirSync(out, { recursive: true })
  const worker = join(out, 'worker.ts')
  writeFileSync(worker, [
    `import { server } from ${JSON.stringify(source)}`,
    ...served.map(({ file, main }) => `import ${file} from ${JSON.stringify(main)}`),
    databases.length ? `import { postgres } from ${JSON.stringify(postgres)}\nexport const engine = postgres` : 'export const engine = undefined',
    `export const config = ${JSON.stringify(config)}`,
    'export const served = {',
    ...served.map(({ id, file, facts }) => `  ${JSON.stringify(id)}: { handlers: ${file}, ...${JSON.stringify(facts)} },`),
    '}',
    'export default server(config, served, engine)',
    '',
  ].join('\n'))
  writeFileSync(join(out, 'index.ts'), [
    "import { config, engine, served } from './worker.ts'",
    `import { jobOf } from ${JSON.stringify(job)}`,
    "export { default } from './worker.ts'",
    `export { Inbox } from ${JSON.stringify(inbox)}`,
    `export { KnownAccount } from ${JSON.stringify(account)}`,
    `export { JobRecords } from ${JSON.stringify(records)}`,
    'export const Job = jobOf(config, served, engine)',
    '',
  ].join('\n'))
  return worker
}
