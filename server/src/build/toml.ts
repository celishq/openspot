import type { TomlTable, TomlValue } from 'smol-toml'

/** Whether `value` is a table. */
export const isTable = (value: TomlValue | undefined): value is TomlTable => typeof value === 'object' && !Array.isArray(value) && !(value instanceof Date)

/** `value` when it is a table, or an empty one. */
export const table = (value: TomlValue | undefined): TomlTable => (isTable(value) ? value : {})

/** `source` with each value changed by `change`. */
export const mapped = <T>(source: TomlTable, change: (name: string, value: TomlValue) => T): Record<string, T> => Object.fromEntries(Object.entries(source).map(([name, value]) => [name, change(name, value)]))
