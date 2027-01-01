import { SCHEDULE, WEBHOOK } from '../automatic/words.ts'
import { parse, type TomlTable, type TomlValue } from 'smol-toml'
import { isTable, mapped, table } from '../toml.ts'
import { type Size, SIZES } from '../frame/html/card.ts'
import type { Declared, Types } from './values.ts'

/** An action as a `spot.toml` declares it: its words and its short name, what a press of it says and waits for, its inputs, the kinds of thing it takes, and where it shows for one. */
export type Action = { title?: string; detail?: string; icon?: string; confirm?: string; code?: string; destructive: boolean; inputs: Types; takes?: string[]; offers?: string[] }

/** The word that asks a spot what it finds for a text. */
export const SEARCH = 'search'

/** The words that ask a spot what its sheet finds for a text, and which rows come after the last one of its sheet. */
export const TEXT_EVENT = 'openspot.sheet.text'
export const MORE_EVENT = 'openspot.sheet.more'

/** What says that a sheet may come without its slow parts, of a spot that is put together from several. */
export const PARTS = 'openspot.parts'

/** The input that says which rows of its list an action acts on, always a list. */
export const ITEMS = 'openspot.items'

const textOf = (value: TomlValue | undefined) => (typeof value === 'string' ? value : undefined)

/** The texts of the list `value` under `key`, when it's one. */
const listed = (key: string, value: TomlValue | undefined) => (Array.isArray(value) ? { [key]: value.map(String) } : {})

const isSize = (value: TomlValue): value is Size => typeof value === 'string' && Object.hasOwn(SIZES, value)

/** The sizes that `size` names: only those of a list, or the one it names before every other. */
function sizesOf(size: TomlValue | undefined): Size[] | undefined {
  const named = [size ?? []].flat().filter(isSize)
  if (!named.length) return undefined
  return Array.isArray(size) ? named : [...new Set([...named, ...(Object.keys(SIZES) as Size[])])]
}

const declaredOf = (_: string, value: TomlValue): Declared => {
  const { type, required, default: other, options, pattern, private: isPrivate } = isTable(value) ? value : { type: value }
  return { type: typeof type === 'string' ? type : 'text', ...(required === true ? { required } : {}), ...(other === undefined ? {} : { default: other }), ...(Array.isArray(options) ? { options: options.map(String) } : {}), ...(typeof pattern === 'string' ? { pattern } : {}), ...(isPrivate === true ? { private: true } : {}) }
}

/** What a `spot.toml` says of a spot, as the build and the page read it. */
export class SpotToml {
  readonly tables: TomlTable
  readonly title?: string
  readonly detail?: string
  readonly icon?: string
  /** The sizes that its card may have, its own first, when it says one. */
  readonly sizes?: Size[]
  readonly actions: Record<string, Action>
  readonly settings: Types
  /** The events that it hears. */
  readonly hears: string[]
  /** The lines of cron at which it runs by itself. */
  readonly schedule: string[]
  /** The words that it hears by itself. */
  readonly automatic: string[]
  /** The file of its program. */
  readonly main?: string
  /** The spot that each binding names, or none for a binding that names none, less those of a database or a bucket. */
  readonly bindings: Record<string, string | undefined>
  /** The database that each binding of one names. */
  readonly databases: Record<string, string>
  /** The bucket that each binding of one names. */
  readonly files: Record<string, string>
  /** What it and its actions ask to use, such as `network`. */
  readonly uses: string[]

  constructor(text: string) {
    this.tables = parse(text)
    const { title, detail, icon, size, actions, settings, on, main, bindings } = this.tables
    this.title = textOf(title)
    this.detail = textOf(detail)
    this.icon = textOf(icon)
    this.sizes = sizesOf(size)
    this.actions = mapped(table(actions), (_, value) => {
      const action = table(value)
      return { title: textOf(action.title), detail: textOf(action.detail), icon: textOf(action.icon), confirm: textOf(action.confirm), ...(textOf(action.code) === undefined ? {} : { code: textOf(action.code) }), destructive: action.destructive === true, inputs: mapped(table(action.inputs), declaredOf), ...listed('takes', action.takes), ...listed('offers', action.offers) }
    })
    this.settings = mapped(table(settings), declaredOf)
    this.hears = Object.keys(table(on))
    const { schedule, webhook } = table(on)
    this.schedule = Array.isArray(schedule) ? schedule.map(String) : schedule === undefined ? [] : [String(schedule)]
    this.automatic = [...(this.schedule.length ? [SCHEDULE] : []), ...(webhook === true ? [WEBHOOK] : [])]
    this.main = textOf(main)
    const bound = Object.entries(table(bindings)).map(([name, value]) => ({ name, spot: textOf(table(value).spot), database: textOf(table(value).database), files: textOf(table(value).files) }))
    this.bindings = Object.fromEntries(bound.filter(({ spot, database, files }) => spot !== undefined || (database === undefined && files === undefined)).map(({ name, spot }) => [name, spot]))
    this.databases = Object.fromEntries(bound.flatMap(({ name, database }) => (database === undefined ? [] : [[name, database]])))
    this.files = Object.fromEntries(bound.flatMap(({ name, files }) => (files === undefined ? [] : [[name, files]])))
    this.uses = [this.tables, ...Object.values(table(actions)).map(table)].flatMap(({ uses }) => (Array.isArray(uses) ? uses.map(String) : Object.keys(table(uses))))
  }

  /** Whether it finds the rows of its sheet for a text itself. */
  get findsRows(): boolean {
    return this.hears.includes(TEXT_EVENT)
  }

  /** Whether its sheet loads more rows as a person scrolls. */
  get loadsMore(): boolean {
    return this.hears.includes(MORE_EVENT)
  }
}
