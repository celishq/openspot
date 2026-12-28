import { textOf, type Value } from '../config.ts'
import type { Field } from '../../frame/lines.ts'
import { textsOf, type Types, typed } from './values.ts'

/** The settings of one call of a spot: what the server gives it, over what the caller's own settings say, over each default. */
export class CallSettings {
  /** Each setting by name, less the secrets. */
  readonly values: Record<string, unknown>
  private readonly given: Record<string, Value>
  private readonly env: object

  constructor(declared: Types, given: Record<string, Value>, fields: Field[], env: object) {
    this.given = given
    this.env = env
    const own = textsOf(fields, 'setting.')
    this.values = Object.fromEntries(Object.entries(declared).flatMap(([name, { type, default: other }]) => {
      if (type === 'secret') return []
      const texts = Object.hasOwn(given, name) ? [this.read(name)] : own.get(name)
      const value = texts ? typed(texts, type) : other
      return value === undefined ? [] : [[name, value]]
    }))
  }

  /** The setting `name`, a secret too; throws when the server gives none, naming the variable it lacks. */
  get(name: string): unknown {
    if (Object.hasOwn(this.values, name)) return this.values[name]
    if (Object.hasOwn(this.given, name)) return this.read(name)
    throw new Error(`This spot has no setting ${name}.`)
  }

  private read(name: string): string {
    const value = this.given[name]
    const found = textOf(value, this.env)
    if (!found) throw new Error(`This server has no ${typeof value === 'string' ? name : value.env}.`)
    return found
  }
}
