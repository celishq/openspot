import { readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { CronLine } from '../automatic/cron-line.ts'
import { TimeZone } from '../time-zone.ts'
import { AUTOMATIC } from '../automatic/words.ts'
import type { SpotFacts } from '../spots/spot.ts'
import { KINDS } from '../entities/entity.ts'
import { RESERVED } from '../spots/spot-env.ts'
import { SEARCH, SpotToml, TEXT_EVENT } from '../spots/spot-toml.ts'
import { isFile, type Types } from '../spots/values.ts'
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
   * What the server needs to know of it: `given` names the settings that the server gives it, `ids` each spot it may bind, `places` each database and each bucket of files, and `isOpen`
   * says whether anyone may run it. Throws when it asks for more than a server gives.
   */
  facts(given: string[], ids: string[], places: { databases: string[]; buckets: string[] }, isOpen: boolean): SpotFacts {
    this.checkUses(isOpen)
    if (this.toml.tables.public !== undefined) this.fail('public is no key. Name the spot in can of [roles.anyone] of server.toml.')
    if (this.toml.loadsMore && !this.toml.findsRows) this.fail(`it loads more rows, so a search of those already loaded misses the rest. Add "${TEXT_EVENT}" = true to [on], and answer it with the rows that it finds.`)
    this.checkCodes()
    this.checkAutomatic()
    const { title = this.id, detail, icon, sizes, tables, schedule, automatic } = this.toml
    return { title, ...(detail === undefined ? {} : { detail }), ...(icon === undefined ? {} : { icon }), ...(sizes === undefined ? {} : { sizes }), ...(this.toml.hears.includes(SEARCH) ? { isSearched: true } : {}), ...(schedule.length ? { schedule: [...new Set(schedule)] } : {}), ...(automatic.length ? { automatic } : {}), inputs: this.inputs, settings: this.settings, bindings: this.bindings(ids), databases: this.placesOf(this.toml.databases, 'database', '[databases]', places.databases), ...this.files(places.buckets), toml: servedToml(this.text, tables, given) }
  }

  /** What each of its actions takes that is neither of `entities` nor a kind of file, by the action: one that it gets as the input of that name, or has facts of. */
  strangers(entities: string[]): [action: string, entity: string][] {
    return Object.entries(this.toml.actions).flatMap(([name, { inputs, takes = [], offers = [] }]) => takes
      .filter((taken) => !KINDS.includes(taken) && !entities.includes(taken) && (Object.hasOwn(inputs, taken) || offers.includes('facts')))
      .map((taken): [string, string] => [name, taken]))
  }

  private bindings(ids: string[]): Record<string, string> {
    return Object.fromEntries(Object.entries(this.toml.bindings).map(([name, spot]) => {
      if (Object.hasOwn(RESERVED, name)) this.fail(`a binding can't be named ${name}, which env holds already.`)
      return [name, spot !== undefined && ids.includes(spot) ? spot : this.fail(`the binding ${name} names no spot of this server.`)]
    }))
  }

  /** What its bindings name of one `kind`, each of which `table` of `server.toml` has among `names`. */
  private placesOf(bound: Record<string, string>, kind: string, table: string, names: string[]): Record<string, string> {
    for (const [name, place] of Object.entries(bound)) {
      if ([this.toml.bindings, this.toml.databases, this.toml.files].filter((each) => Object.hasOwn(each, name)).length > 1) this.fail(`the binding ${name} names two things. Make it two.`)
      if (!names.includes(place)) this.fail(`the binding ${name} names the ${kind} ${place}, which ${table} of server.toml doesn't.`)
    }
    return bound
  }

  /** The buckets that it binds: one at most when people send it files, so each file has one place to go. */
  private files(names: string[]): { files?: Record<string, string> } {
    const files = this.placesOf(this.toml.files, 'bucket', '[files]', names)
    const count = Object.keys(files).length
    const action = Object.keys(this.inputs).find((name) => Object.values(this.inputs[name]).some(({ type }) => isFile(type)))
    if (action && count === 0) this.fail(`${action} takes a file, and no bucket gets it. Name one of [files] of server.toml in [bindings], such as receipts = { files = "receipts" }.`)
    if (action && count > 1) this.fail(`${action} takes a file, so bind one bucket, and not ${count}.`)
    return count ? { files } : {}
  }

  /** Each `code` is letters, since a number after them is a value, and two actions share one only when a pattern tells their numbers apart. */
  private checkCodes(): void {
    const coded = Object.entries(this.toml.actions).flatMap(([name, { code, inputs }]) => (code === undefined ? [] : [{ name, code: code.toLowerCase(), isTold: Object.values(inputs).some(({ type, pattern }) => type === 'number' && pattern !== undefined) }]))
    for (const [name, action] of Object.entries(table(this.toml.tables.actions))) {
      const { code } = table(action)
      if (code !== undefined && !(typeof code === 'string' && /^\p{L}+$/u.test(code))) this.fail(`code of ${name} takes letters, such as "BC", and got ${String(code)}.`)
    }
    for (const { name, code, isTold } of coded) {
      const other = coded.find((each) => each.name !== name && each.code === code)
      if (other && !isTold) this.fail(`${name} and ${other.name} have one code. Give each another, or give the number of each a pattern that tells them apart.`)
    }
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
