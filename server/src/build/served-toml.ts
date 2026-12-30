import { parse, type TomlTable } from 'smol-toml'
import { AUTOMATIC } from '../automatic/words.ts'
import { isTable } from '../toml.ts'

/** What only the server does with a spot, so a Mac that adds it never does it too. */
const OWN = ['bindings', ...AUTOMATIC.map((word) => `on.${word}`)]

/** `toml` less its bindings, the words it hears by itself and the settings of `hidden`, and less each of these tables that then holds nothing. */
function without(toml: TomlTable, hidden: string[]): TomlTable {
  const names: Record<string, readonly string[]> = { on: AUTOMATIC, settings: hidden }
  return Object.fromEntries(Object.entries(toml).flatMap(([key, value]) => {
    if (key === 'bindings') return []
    if (!Object.hasOwn(names, key) || !isTable(value)) return [[key, value]]
    const left = Object.entries(value).filter(([name]) => !names[key].includes(name))
    return left.length ? [[key, Object.fromEntries(left)]] : []
  }))
}

/** Whether `text` holds a whole table or value, and not only the start of a list. */
function isWhole(text: string): boolean {
  try {
    return parse(text) !== undefined
  } catch {
    return false
  }
}

/** The `text` of a `spot.toml`, which `toml` holds parsed, as the server gives it: less its bindings, the words it hears by itself and the settings of `hidden`, which are the server's; throws when a line of one can't be told from the rest. */
export function servedToml(text: string, toml: TomlTable, hidden: string[]): string {
  const gone = [...OWN, ...hidden.map((name) => `settings.${name}`)]
  let table = ''
  let begun = ''
  const served = text.split(/(?<=\n)/).filter((line) => {
    if (begun) {
      begun = isWhole(begun + line) ? '' : begun + line
      return false
    }
    const header = /^\s*\[\s*([^[\]]+?)\s*\]/.exec(line)
    if (header) table = header[1]
    const key = header ? table : [table, /^\s*([\w.-]+)\s*=/.exec(line)?.[1]].filter(Boolean).join('.')
    const isGone = gone.some((name) => key === name || key.startsWith(`${name}.`) || table === name)
    if (isGone && !isWhole(line)) begun = line
    return !isGone
  }).join('').replace(/^[ \t]*\[settings\][^\n]*\n(?=\s*(\[(?!settings\.)|$(?![\s\S])))/m, '').replace(/\s*$/, '\n')
  const { on, ...others } = parse(served)
  const read = isTable(on) && !Object.keys(on).length ? others : parse(served)
  if (JSON.stringify(read) !== JSON.stringify(without(toml, hidden))) throw new Error(`Write [bindings], schedule, webhook and each setting that server.toml gives, ${hidden.join(', ') || 'none here'}, each on lines of its own.`)
  return served
}
