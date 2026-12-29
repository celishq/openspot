import { parse, type TomlTable } from 'smol-toml'
import { isTable } from '../toml.ts'

/** `toml` less its bindings and the settings of `hidden`. */
function without({ bindings: _, ...toml }: TomlTable, hidden: string[]): TomlTable {
  if (!isTable(toml.settings)) return toml
  const { settings, ...rest } = toml
  const left = Object.entries(settings as TomlTable).filter(([name]) => !hidden.includes(name))
  return left.length ? { ...toml, settings: Object.fromEntries(left) } : rest
}

/** The `text` of a `spot.toml`, which `toml` holds parsed, as the server gives it: less its bindings and the settings of `hidden`, which are the server's; throws when a line of one can't be told from the rest. */
export function servedToml(text: string, toml: TomlTable, hidden: string[]): string {
  let table = ''
  const served = text.split(/(?<=\n)/).filter((line) => {
    const header = /^\s*\[\s*([^[\]]+?)\s*\]/.exec(line)
    if (header) table = header[1]
    const key = header ? table : [table, /^\s*([\w.-]+)\s*=/.exec(line)?.[1]].filter(Boolean).join('.')
    if (/^bindings(\.|$)/.test(key)) return false
    return !hidden.some((name) => key === `settings.${name}` || key.startsWith(`settings.${name}.`) || table === `settings.${name}`)
  }).join('').replace(/^[ \t]*\[settings\][^\n]*\n(?=\s*(\[(?!settings\.)|$(?![\s\S])))/m, '').replace(/\s*$/, '\n')
  if (JSON.stringify(parse(served)) !== JSON.stringify(without(toml, hidden))) throw new Error(`Write [bindings] and each setting that server.toml gives, ${hidden.join(', ') || 'none here'}, one on a line, or in a table of its own.`)
  return served
}
