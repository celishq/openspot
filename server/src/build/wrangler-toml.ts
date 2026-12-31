import { parse, type TomlTable, type TomlValue } from 'smol-toml'
import { table } from '../toml.ts'
import type { ServerFolder } from './server-folder.ts'

/** One thing that a server needs in its `wrangler.toml`: what it's called, and the lines that add it; none for what only a person can add, with `how`. */
type Need = { name: string; lines?: string; how?: string }

const NODE = 'nodejs_compat'
const OBJECTS = { ACCOUNTS: 'KnownAccount', JOB_RECORDS: 'JobRecords', RUNS: 'AutomaticRuns' }

const tablesOf = (value: TomlValue | undefined): TomlTable[] => (Array.isArray(value) ? value.map((each) => table(each)) : [])
const textsOf = (value: TomlValue | undefined): string[] => (Array.isArray(value) ? value.map(String) : [])

/** The `wrangler.toml` of a server, by which Cloudflare builds and runs it. */
export class WranglerToml {
  readonly text: string
  private readonly toml: TomlTable

  constructor(text: string) {
    this.text = text
    this.toml = parse(text)
  }

  /** The start of one, for a Worker named after `folder`. */
  static named(folder: string): WranglerToml {
    const name = folder.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'spots'
    return new WranglerToml(`name = "${name}"\nmain = ".temp/index.ts"\ncompatibility_date = "2026-06-01"\n\n[build]\ncommand = "npx openspot-server build"\n`)
  }

  /** What the server of `folder` needs and this doesn't have. */
  lacks(folder: ServerFolder): Need[] {
    return [...this.flagLacks(folder), ...this.objectLacks(folder), ...this.workflowLacks(folder), ...this.cronLacks(folder), ...this.databaseLacks(folder)]
  }

  /** This one with all that `folder` needs, but for what only a person can add. Each line that it has stays; throws when the new ones don't fit beside them. */
  completed(folder: ServerFolder): WranglerToml {
    const needs = this.lacks(folder).filter(({ lines }) => lines !== undefined)
    const flag = needs.some(({ name }) => name === NODE)
    const added = needs.filter(({ name }) => name !== NODE).map(({ lines }) => `\n${lines}\n`).join('')
    const text = `${(flag ? this.flagged() : this.text).replace(/\n*$/, '\n')}${added}`
    try {
      const completed = new WranglerToml(needs.length ? text : this.text)
      if (!completed.lacks(folder).some(({ lines }) => lines !== undefined)) return completed
    } catch {}
    throw new Error(`The new lines don't fit in this wrangler.toml. Add them yourself:\n\n${needs.map(({ lines }) => lines).join('\n\n')}`)
  }

  private get flags(): string[] {
    return textsOf(this.toml.compatibility_flags)
  }

  /** The names of the Durable Object classes that its migrations have made and not deleted since. */
  private get classes(): Set<string> {
    const classes = new Set<string>()
    for (const { new_classes, new_sqlite_classes, renamed_classes, deleted_classes } of tablesOf(this.toml.migrations)) {
      for (const name of [...textsOf(new_classes), ...textsOf(new_sqlite_classes)]) classes.add(name)
      for (const { from, to } of tablesOf(renamed_classes)) {
        classes.delete(String(from))
        classes.add(String(to))
      }
      for (const name of textsOf(deleted_classes)) classes.delete(name)
    }
    return classes
  }

  /** A tag that no migration has yet. */
  private get nextTag(): string {
    const tags = tablesOf(this.toml.migrations).map(({ tag }) => String(tag))
    let number = tags.length + 1
    while (tags.includes(`v${number}`)) number++
    return `v${number}`
  }

  private flagLacks({ config }: ServerFolder): Need[] {
    return Object.keys(config.databases ?? {}).length && !this.flags.includes(NODE) ? [{ name: NODE, lines: `compatibility_flags = ${JSON.stringify([...this.flags, NODE])}` }] : []
  }

  private objectLacks({ hasJobs, hasRuns }: ServerFolder): Need[] {
    const needed = Object.entries(OBJECTS).filter(([name]) => name === 'ACCOUNTS' || (name === 'JOB_RECORDS' ? hasJobs : hasRuns))
    const bound = tablesOf(table(this.toml.durable_objects).bindings).map(({ name }) => name)
    const made = needed.map(([, type]) => type).filter((type) => !this.classes.has(type))
    return [
      ...needed.filter(([name]) => !bound.includes(name)).map(([name, type]) => ({ name, lines: `[[durable_objects.bindings]]\nname = "${name}"\nclass_name = "${type}"` })),
      ...(made.length ? [{ name: `the migration of ${made.join(', ')}`, lines: `[[migrations]]\ntag = "${this.nextTag}"\nnew_sqlite_classes = [${made.map((type) => `"${type}"`).join(', ')}]` }] : []),
    ]
  }

  private workflowLacks({ hasJobs }: ServerFolder): Need[] {
    if (!hasJobs || tablesOf(this.toml.workflows).some(({ binding }) => binding === 'JOBS')) return []
    return [{ name: 'JOBS', lines: `[[workflows]]\nname = "${String(this.toml.name ?? 'spots')}-jobs"\nbinding = "JOBS"\nclass_name = "Job"` }]
  }

  /** Any cron trigger will do, since each only has the server look at its schedules. */
  private cronLacks({ hasSchedule }: ServerFolder): Need[] {
    return hasSchedule && !textsOf(table(this.toml.triggers).crons).length ? [{ name: 'a cron trigger', lines: '[triggers]\ncrons = ["*/5 * * * *"]' }] : []
  }

  private databaseLacks({ config }: ServerFolder): Need[] {
    const bound = tablesOf(this.toml.hyperdrive).map(({ binding }) => binding)
    return Object.entries(config.databases ?? {}).filter(([, binding]) => !bound.includes(binding)).map(([name, binding]) => ({
      name: `the Hyperdrive ${binding}`,
      how: `Make the Hyperdrive with npx wrangler hyperdrive create ${name} --caching-disabled --connection-string="<address>", and add a [[hyperdrive]] with binding = "${binding}" and the id that it prints.`,
    }))
  }

  /** Its text with the flag of Node in its `compatibility_flags`, which stands above every table. */
  private flagged(): string {
    if (this.flags.length) return this.text.replace(/^([ \t]*compatibility_flags\s*=\s*\[)/m, `$1"${NODE}", `)
    return this.toml.compatibility_flags === undefined ? this.text.replace(/^([ \t]*compatibility_date[^\n]*\n)|^/m, `$1compatibility_flags = ["${NODE}"]\n`) : this.text.replace(/^([ \t]*compatibility_flags\s*=\s*)\[\s*\]/m, `$1["${NODE}"]`)
  }
}
