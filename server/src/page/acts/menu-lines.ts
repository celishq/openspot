/** The number that a line of a menu takes, and what runs with it. */
export interface Asked {
  /** What the number has to match, when its action says so. */
  pattern?: string
  run: (value: string) => void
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
  run: () => void
}

/** A menu of as many lines is searched, as in the app, even when no line needs it. */
const LONG = 3

const wordsOf = (text: string) => text.toLowerCase().split(/[\s…]+/).filter(Boolean)

/** Whether each word of `query` starts a word of `line`, or is its code. */
function names({ label, code }: MenuLine, query: string): boolean {
  const all = [...wordsOf(label), ...(code ? [code.toLowerCase()] : [])]
  return wordsOf(query).every((word) => all.some((each) => each.startsWith(word)))
}

const isCode = ({ code }: MenuLine, text: string) => code?.toLowerCase() === text.toLowerCase()

/** A number at the end of what a person typed, after the words or the code that it is for: `75`, `budget 75` or `BC=75`. */
const TYPED = /^(.*?)\s*(=?)\s*(\d+(?:\.\d*)?|\.\d+)$/

/** `line` with the number that a person typed for it, when it takes one. */
function given(line: MenuLine, query: string): MenuLine | undefined {
  const { label, code, asks } = line
  const [, words = '', equals = '', value = ''] = TYPED.exec(query) ?? []
  if (!asks || !value || (asks.pattern !== undefined && !new RegExp(asks.pattern).test(value))) return undefined
  if (equals ? !isCode(line, words) : !names(line, words)) return undefined
  return { ...line, label: `${label.replace(/…$/, '')} ${value}`, code: code && `${code}=${value}`, run: () => asks.run(value) }
}

/** Whether a menu of `lines` has a search, so a person can type a number or a line that doesn't show. */
export const isSearched = (lines: MenuLine[]) => lines.length >= LONG || lines.some(({ asks, isRare }) => asks || isRare)

/** What a menu of `lines` shows for `query`: without one, all but the rare, unless it has no other; else those that take its number, then those that it names, the one of that code first. */
export function linesFor(lines: MenuLine[], query: string): MenuLine[] {
  const text = query.trim()
  if (!text) return lines.some(({ isRare }) => !isRare) ? lines.filter(({ isRare }) => !isRare) : lines
  const named = lines.filter((line) => names(line, text))
  return [...lines.flatMap((line) => given(line, text) ?? []), ...named.filter((line) => isCode(line, text)), ...named.filter((line) => !isCode(line, text))]
}
