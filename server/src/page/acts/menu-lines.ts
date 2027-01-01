/** The number that a line of a menu takes, and what runs with it. */
export interface Asked {
  /** What the number has to match, when its action says so. */
  pattern?: string
  /** Whether it's all that the line needs, so the menu asks for it. */
  isAll?: boolean
  run: (value: string, then?: () => void) => void
}

/** A line of the menu: what it says, and what choosing it does. */
export interface MenuLine {
  label: string
  icon?: string
  isBad?: boolean
  /** The short name that finds it, such as BC, which shows at its end. */
  code?: string
  /** Whether it shows only once a person types for it. */
  isRare?: boolean
  asks?: Asked
  /** Does it, and `then` what comes after it once it's done. */
  run: (then?: () => void) => void
}

/** A menu of as many lines is searched, as in the app, even when no line needs it. */
const LONG = 3

const wordsOf = (text: string) => text.toLowerCase().split(/[\s…]+/).filter(Boolean)

/** Whether each word of `query` starts a word of `line`, or is its code. */
function names({ label, code }: MenuLine, query: string): boolean {
  const all = [...wordsOf(label), ...(code ? [code.toLowerCase()] : [])]
  return wordsOf(query).every((word) => all.some((each) => each.startsWith(word)))
}

/** What `line` is called in front of a number. */
export const calledOf = ({ label }: MenuLine) => label.replace(/…$/, '')

const isCode = ({ code }: MenuLine, text: string) => code?.toLowerCase() === text.toLowerCase()

/** A number at the end of what a person typed, after the words or the code that it is for: `75`, `budget 75` or `BC=75`. */
const TYPED = /^(.*?)\s*(=?)\s*(\d+(?:\.\d*)?|\.\d+)$/

/** `line` with the number that a person typed for it, when it takes one. */
function given(line: MenuLine, query: string): MenuLine | undefined {
  const { code, asks } = line
  const [, words = '', equals = '', value = ''] = TYPED.exec(query) ?? []
  if (!asks || !value || (asks.pattern !== undefined && !new RegExp(asks.pattern).test(value))) return undefined
  if (equals ? !isCode(line, words) : !names(line, words)) return undefined
  return { ...line, asks: undefined, label: `${calledOf(line)} ${value}`, code: code && `${code}=${value}`, run: (then) => asks.run(value, then) }
}

/** One line for the several codes that a person typed, such as `BC=75 B=500`, each of another name: it runs them in turn, each once the one before is done. */
function several(lines: MenuLine[], text: string): MenuLine[] {
  const typed = text.split(/\s+/)
  const found = typed.map((each) => (each.includes('=') ? lines.flatMap((line) => given(line, each) ?? [])[0] : lines.find((line) => isCode(line, each) && !line.asks)))
  const all = found.filter((line) => line !== undefined)
  const codes = new Set(typed.map((each) => each.split('=')[0].toLowerCase()))
  if (typed.length < 2 || all.length < typed.length || codes.size < typed.length) return []
  return [{ label: all.map(({ label }) => label).join(', '), run: (then) => all.reduceRight<(() => void) | undefined>((next, line) => () => line.run(next), then)?.() }]
}

/** Whether a menu of `lines` has a search, so a person can type a number or a line that doesn't show. */
export const isSearched = (lines: MenuLine[]) => lines.length >= LONG || lines.some(({ asks, isRare }) => asks || isRare)

/** What a menu says when `query` finds no line, or is no number that the line `asking` for one takes. */
export function missOf(query: string, asking?: MenuLine): string {
  if (!asking) return `No action matches “${query}”`
  return query.trim() ? `${calledOf(asking)} doesn't take “${query.trim()}”` : 'Type a number'
}

/** What a menu of `lines` shows for `query`: while a line is `asking` for its number, that line with it; without one, all but the rare, unless it has no other; else those that take its number, then those that it names, the one of that code first. */
export function linesFor(lines: MenuLine[], query: string, asking?: MenuLine): MenuLine[] {
  const text = query.trim()
  if (asking) return /^[\d.]+$/.test(text) ? [given(asking, text) ?? []].flat() : []
  if (!text) return lines.some(({ isRare }) => !isRare) ? lines.filter(({ isRare }) => !isRare) : lines
  const named = lines.filter((line) => names(line, text))
  return [...several(lines, text), ...lines.flatMap((line) => given(line, text) ?? []), ...named.filter((line) => isCode(line, text)), ...named.filter((line) => !isCode(line, text))]
}
