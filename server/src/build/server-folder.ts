import { mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { extname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { Access } from '../access/access.ts'
import type { Config } from '../config.ts'
import { configOf, tomlOf } from './server-toml.ts'
import { SpotFolder } from './spot-folder.ts'
import { SCHEDULE } from '../automatic/words.ts'

/** The path of a module of this package, as its source or as its build, whichever runs. */
const moduleOf = (name: string) => fileURLToPath(new URL(`../${name}${extname(import.meta.url)}`, import.meta.url))

const [source, inbox, account, records, job, runs, postgres] = ['server', 'channels/inbox', 'access/known-account', 'jobs/job-records', 'jobs/job', 'automatic/automatic-runs', 'databases/postgres'].map(moduleOf)

/** The folder of a server: what its `server.toml` says, with each file of `more` that exists over it, and the spots of its `spots/` by their ids. */
export class ServerFolder {
  readonly config: Config
  readonly spots: Record<string, SpotFolder>

  constructor(path: string, more: string[] = []) {
    const names = readdirSync(join(path, 'spots')).filter((name) => name.endsWith('.spot')).sort()
    this.spots = Object.fromEntries(names.map((name) => new SpotFolder(join(path, 'spots', name))).map((spot) => [spot.id, spot]))
    this.config = configOf(tomlOf([join(path, 'server.toml'), ...more]), this.spots)
  }

  /** What its author should know and a build can do without: each entity that a spot takes and `server.toml` doesn't name, so what the spot has for it shows nowhere, and each that no spot opens. */
  get notes(): string[] {
    const entities = Object.keys(this.config.entities ?? {})
    const taken = Object.values(this.spots).flatMap((spot) => spot.strangers(entities).map(([action, entity]) => ({ action: `${spot.id}.${action}`, entity })))
    const closed = Object.entries(this.config.entities ?? {}).filter(([, { open }]) => open === undefined).map(([name]) => `[entities.${name}] has no open, so no row leads to the page of a ${name}. Name the spot that prints it, such as open = "${name}s".`)
    return [...closed, ...[...new Set(taken.map(({ entity }) => entity))].map((name) => `server.toml names no ${name}, so nothing shows of ${taken.filter(({ entity }) => entity === name).map(({ action }) => action).join(', ')}. Add [entities.${name}] with its key, such as key = "email".`)]
  }

  /** Whether a spot of it has jobs. */
  get hasJobs(): boolean {
    return Object.values(this.spots).some((spot) => spot.hasJobs)
  }

  /** Whether a spot of it runs by itself. */
  get hasRuns(): boolean {
    return Object.values(this.spots).some(({ automatic }) => automatic.length > 0)
  }

  /** Whether a spot of it runs at set times. */
  get hasSchedule(): boolean {
    return Object.values(this.spots).some(({ automatic }) => automatic.includes(SCHEDULE))
  }

  /**
   * Writes the worker that serves it into `out`, and returns its path. `index.ts` beside it, the Worker's main, adds the Durable Objects, the
   * workflow of the jobs and the clock of the spots. The driver of the databases is there only for a server that has one, since it needs `nodejs_compat`.
   */
  writeWorker(out: string): string {
    const { config, spots } = this
    const databases = Object.keys(config.databases ?? {})
    const places = { databases, buckets: Object.keys(config.files ?? {}) }
    const access = new Access(config)
    const served = Object.values(spots).map((spot, index) => ({
      id: spot.id,
      file: `spot${index}`,
      main: spot.main,
      facts: spot.facts(Object.keys(config.settings[spot.id]), Object.keys(spots), places, access.isOpen(spot.id)),
    }))
    rmSync(out, { recursive: true, force: true })
    mkdirSync(out, { recursive: true })
    const worker = join(out, 'worker.ts')
    writeFileSync(worker, [
      `import { server } from ${JSON.stringify(source)}`,
      ...served.map(({ file, main }) => `import ${file} from ${JSON.stringify(main)}`),
      ...(databases.length ? [`import { postgres as engine } from ${JSON.stringify(postgres)}`] : []),
      `const config = ${JSON.stringify(config)}`,
      'const served = {',
      ...served.map(({ id, file, facts }) => `  ${JSON.stringify(id)}: { handlers: ${file}, ...${JSON.stringify(facts)} },`),
      '}',
      `export const build = { config, served${databases.length ? ', engine' : ''} }`,
      'export default server(build)',
      '',
    ].join('\n'))
    writeFileSync(join(out, 'index.ts'), [
      `import { build } from ${JSON.stringify('./worker.ts')}`,
      `import { jobOf } from ${JSON.stringify(job)}`,
      `import { automaticRunsClass } from ${JSON.stringify(runs)}`,
      `export { default } from ${JSON.stringify('./worker.ts')}`,
      `export { Inbox } from ${JSON.stringify(inbox)}`,
      `export { KnownAccount } from ${JSON.stringify(account)}`,
      `export { JobRecords } from ${JSON.stringify(records)}`,
      'export const Job = jobOf(build)',
      'export const AutomaticRuns = automaticRunsClass(build)',
      '',
    ].join('\n'))
    return worker
  }
}
