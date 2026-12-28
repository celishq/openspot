import { readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { RESERVED, type SpotFacts } from '../spots/spot.ts'
import { SpotToml } from '../spots/spot-toml.ts'
import type { Types } from '../spots/values.ts'
import { servedToml } from './served-toml.ts'
import { mapped, table } from '../toml.ts'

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
    const { main } = this.toml.tables
    return typeof main === 'string' && /^[\w.-]+\.js$/.test(main) ? join(this.path, main) : this.fail('a server runs only a spot whose main is a .js file.')
  }

  /** Whether it has a binding to `spot`. */
  binds(spot: string): boolean {
    return Object.values(table(this.toml.tables.bindings)).some((value) => table(value).spot === spot)
  }

  /**
   * What the server needs to know of it: `given` names the settings that the server gives it, `ids` each spot it may bind, and `isOpen`
   * says whether anyone may run it. Throws when it asks for more than a server gives.
   */
  facts(given: string[], ids: string[], isOpen: boolean): SpotFacts {
    this.checkUses(isOpen)
    if (this.toml.tables.public !== undefined) this.fail('public is no key. Name the spot in can of [roles.anyone] of server.toml.')
    const { title = this.id, detail, icon, tables } = this.toml
    return { title, ...(detail === undefined ? {} : { detail }), ...(icon === undefined ? {} : { icon }), inputs: this.inputs, settings: this.settings, bindings: this.bindings(ids), toml: servedToml(this.text, tables, given) }
  }

  private bindings(ids: string[]): Record<string, string> {
    return mapped(table(this.toml.tables.bindings), (name, value) => {
      const { spot } = table(value)
      if (RESERVED.includes(name)) this.fail(`a binding can't be named ${name}, which env holds already.`)
      return typeof spot === 'string' && ids.includes(spot) ? spot : this.fail(`the binding ${name} names no spot of this server.`)
    })
  }

  private checkUses(isOpen: boolean): void {
    const all = [this.toml.tables, ...Object.values(table(this.toml.tables.actions)).map(table)].flatMap(({ uses }) => (Array.isArray(uses) ? uses.map(String) : Object.keys(table(uses))))
    const refused = [...new Set(all)].filter((use) => use !== 'network')
    if (refused.length) this.fail(`a server gives a spot only network, and this one uses ${refused.join(', ')}.`)
    if (!isOpen && this.toml.tables.uses !== undefined) this.fail("the server writes the [uses.network] of a spot that isn't open to anyone. Remove its uses.")
  }

  private fail(why: string): never {
    throw new Error(`${this.path}: ${why}`)
  }
}
