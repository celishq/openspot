import type { Field } from '../frame/lines.ts'

/** An input or a setting as a `spot.toml` declares it: its type, such as `number` or `[text]`, whether it must be there, its default, the options of a choice, its pattern, and whether the log leaves it out. */
export type Declared = { type: string; required?: boolean; default?: unknown; options?: string[]; pattern?: string; private?: boolean }

/** Each declared input of an action, or setting of a spot, by its name. */
export type Types = Record<string, Declared>

/** Whether an input of `type` takes a file, or a list of them. */
export const isFile = (type: string) => type === 'file' || type === '[file]'

function oneOf(text: string, type: string): unknown {
  if (type === 'bool') return text === 'true' || (text === 'false' ? false : text)
  if (type !== 'number' && type !== 'duration') return text
  return text.trim() === '' || Number.isNaN(Number(text)) ? text : Number(text)
}

/** The value that `texts` give by `type`: a list, or the last of them. */
export function typed(texts: string[], type: string): unknown {
  return type.startsWith('[') ? texts.map((text) => oneOf(text, type.slice(1, -1))) : oneOf(texts[texts.length - 1], type)
}

/** The texts of the `fields` whose key starts with `prefix`, by the rest of the key. */
export function textsOf(fields: Field[], prefix: string): Map<string, string[]> {
  const grouped = new Map<string, string[]>()
  for (const { key, value } of fields) {
    if (key.startsWith(prefix)) grouped.set(key.slice(prefix.length), [...(grouped.get(key.slice(prefix.length)) ?? []), value])
  }
  return grouped
}
