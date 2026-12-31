import { Upload } from '../files/upload.ts'
import { Refusal } from '../refusal.ts'
import type { Declared, Types } from './values.ts'

const DAY = /^\d{4}-\d{2}-\d{2}(T.+)?$/

/** Whether a value is of a type, and the words that name the type, for each type that not every value fits. */
const KINDS: Record<string, { fits: (value: unknown) => boolean; words: string }> = {
  number: { fits: (value) => Number.isFinite(value), words: 'a number' },
  duration: { fits: (value) => Number.isFinite(value) && Number(value) >= 0, words: 'a number of seconds' },
  bool: { fits: (value) => typeof value === 'boolean', words: 'true or false' },
  date: { fits: (value) => typeof value === 'string' && DAY.test(value) && !Number.isNaN(Date.parse(value)), words: 'a date, such as 2026-11-22 or 2026-11-22T09:00:00Z' },
  url: { fits: (value) => typeof value === 'string' && URL.canParse(value), words: 'a URL, such as https://example.com' },
  file: { fits: (value) => Upload.of(value) !== undefined, words: 'a file that was sent to this server' },
}

const refused = (why: string) => new Refusal(why, 400)

/** Throws a refusal when one value of the input `name` isn't as `declared`. */
function check(name: string, value: unknown, { type, options = [], pattern }: Declared): void {
  const isList = type.startsWith('[')
  const kind = isList ? type.slice(1, -1) : type
  for (const one of isList ? [value].flat() : [value]) {
    if (kind === 'choice' && !options.includes(String(one))) throw refused(`${name} must be one of: ${options.join(', ')}.`)
    if (Object.hasOwn(KINDS, kind) && !KINDS[kind].fits(one)) throw refused(`${name} must be ${KINDS[kind].words}.`)
    if (pattern !== undefined && !new RegExp(pattern).test(String(one))) throw refused(`${name} isn't in the form that it needs.`)
  }
}

/**
 * The `input` of `word` with the default of each one not given. An empty value of any type but `text` is one not given. Throws a refusal when a
 * required one is missing or empty, or a value isn't of its type.
 */
export function checkedInputs(word: string, input: Record<string, unknown>, types: Types): Record<string, unknown> {
  const checked = { ...input }
  for (const [name, declared] of Object.entries(types)) {
    const value = input[name]
    if (value !== undefined && value !== null && (value !== '' || (declared.type === 'text' && !declared.required))) {
      check(name, value, declared)
      continue
    }
    delete checked[name]
    if (declared.default !== undefined) checked[name] = declared.default
    else if (declared.required && !(/^\[?attachment\b/.test(declared.type) && Object.keys(input).some((key) => key.startsWith(`${name}.`)))) throw refused(`${word} needs ${name}.`)
  }
  return checked
}
