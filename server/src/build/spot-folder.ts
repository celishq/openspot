import { readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { CronLine } from '../automatic/cron-line.ts'
import { TimeZone } from '../time-zone.ts'
import { AUTOMATIC } from '../automatic/words.ts'
import type { SpotFacts } from '../spots/spot.ts'
import { RESERVED } from '../spots/spot-env.ts'
import { SEARCH, SpotToml, TEXT_EVENT } from '../spots/spot-toml.ts'
import type { Types } from '../spots/values.ts'
import { table } from '../toml.ts'
import { servedToml } from './served-toml.ts'

/** The folder of a spot that a server runs, such as `stripe.spot`, and what its `spot.toml` says. */
export class SpotFolder {
  readonly id: string
  /** The inputs of each action, by the action's name. */
  readonly inputs: Record<string, Types>
  readonly settings: Types
  private readonly path: string
  private readonly text: string
  private readonly toml: SpotToml

  constructor(path: string) {
    this.path = path
    this.id = basename(path, '.spot')
    this.text = readFileSync(join(path, 'spot.toml'), 'utf8')
    this.toml = new SpotToml(this.text)
    this.inputs = Object.fromEntries(Object.entries(this.toml.actions).map(([name, { inputs }]) => [name, inputs]))
    this.settings = this.toml.settings
  }

  /** The path of its program; throws when that isn't one JavaScript file. */
  get main(): string {
    const { main } = this.toml
    return main !== undefined && /^[\w.-]+\.js$/.test(main) ? join(this.path, main) : this.fail('a server runs only a spot whose main is a .js file.')
  }

  /** The words that it hears by itself. */
  get automatic(): string[] {
    return this.toml.automatic
  }

  /** Whether its program names `jobs`, by what its file says. */
  get hasJobs(): boolean {
    return /(^|[\s{,])jobs\s*[:,}(]/m.test(readFileSync(this.main, 'utf8'))
  }

  /** Whether it has a binding to `spot`. */
  binds(spot: string): boolean {
    return Object.values(this.toml.bindings).includes(spot)
  }

  /**
   * What the server needs to know of it: `given` names the settings that the server gives it, `ids` each spot it may bind, `databases` each database, and `isOpen`
   * says whether anyone may run it. Throws when it asks for more than a server gives.
   */
  facts(given: string[], ids: string[], databases: string[], isOpen: boolean): SpotFacts {
    this.checkUses(isOpen)
    if (this.toml.tables.public !== undefined) this.fail('public is no key. Name the spot in can of [roles.anyone] of server.toml.')
    if (this.toml.loadsMore && !this.toml.findsRows) this.fail(`it loads more rows, so a search of those already loaded misses the rest. Add "${TEXT_EVENT}" = true to [on], and answer it with the rows that it finds.`)
    this.checkAutomatic()
    const { title = this.id, detail, icon, sizes, tables, schedule, automatic } = this.toml
    return { title, ...(detail === undefined ? {} : { detail }), ...(icon === undefined ? {} : { icon }), ...(sizes === undefined ? {} : { sizes }), ...(this.toml.hears.includes(SEARCH) ? { isSearched: true } : {}), ...(schedule.length ? { schedule: [...new Set(schedule)] } : {}), ...(automatic.length ? { automatic } : {}), inputs: this.inputs, settings: this.settings, bindings: this.bindings(ids), databases: this.databases(databases), toml: servedToml(this.text, tables, given) }
  }

  private bindings(ids: string[]): Record<string, string> {
    return Object.fromEntries(Object.entries(this.toml.bindings).map(([name, spot]) => {
      if (Object.hasOwn(RESERVED, name)) this.fail(`a binding can't be named ${name}, which env holds already.`)
      return [name, spot !== undefined && ids.includes(spot) ? spot : this.fail(`the binding ${name} names no spot of this server.`)]
    }))
  }

  private databases(names: string[]): Record<string, string> {
    for (const [name, database] of Object.entries(this.toml.databases)) {
      if (Object.hasOwn(this.toml.bindings, name)) this.fail(`the binding ${name} names a spot and a database. Make it two.`)
      if (!names.includes(database)) this.fail(`the binding ${name} names the database ${database}, which [databases] of server.toml doesn't.`)
    }
    return this.toml.databases
  }

  private checkAutomatic(): void {
    const taken = AUTOMATIC.find((word) => Object.hasOwn(this.inputs, word))
    if (taken) this.fail(`an action can't be named ${taken}, a word that the spot hears by itself.`)
    if (!['undefined', 'boolean'].includes(typeof table(this.toml.tables.on).webhook)) this.fail('webhook of [on] takes true, and your function webhook checks who calls.')
    for (const line of this.toml.schedule) {
      if (!this.isDue(line)) this.fail(`the schedule ${line} never comes.`)
    }
  }

  private isDue(line: string): boolean {
    try {
      return new CronLine(line).next(Date.now(), new TimeZone()) !== undefined
    } catch (error) {
      return this.fail((error as Error).message)
    }
  }

  private checkUses(isOpen: boolean): void {
    const refused = [...new Set(this.toml.uses)].filter((use) => use !== 'network')
    if (refused.length) this.fail(`a server gives a spot only network, and this one uses ${refused.join(', ')}.`)
    if (!isOpen && this.toml.tables.uses !== undefined) this.fail("the server writes the [uses.network] of a spot that isn't open to anyone. Remove its uses.")
  }

  private fail(why: string): never {
    throw new Error(`${this.path}: ${why}`)
  }
}
