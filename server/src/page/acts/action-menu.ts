/** The number that the action of a line takes, and what runs with it. */
export interface NumberInput {
  /** What the number has to match, when its action says so. */
  pattern?: string
  /** Whether it's all that the action takes, so the menu asks for it. */
  isOnly?: boolean
  /** Whether the action needs one; else the line also runs with none. */
  isRequired?: boolean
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
  number?: NumberInput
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

/** What a line is called in front of a number. */
const calledOf = ({ label }: MenuLine) => label.replace(/…$/, '')

const isCode = ({ code }: MenuLine, text: string) => code?.toLowerCase() === text.toLowerCase()

/** A number at the end of what a person typed, after the words or the code that it is for: `75`, `budget 75`, `BC=-5` or `0,23`. One such as `1,000` is none, since it's a thousand to some and one to others. */
const TYPED = /^(.*?)\s*(=?)\s*(?!-?[1-9]\d{0,2},\d{3}$)(-?(?:\d+(?:[.,]\d*)?|[.,]\d+))$/

interface Typed {
  words: string
  isOfCode: boolean
  value: string
}

function typedIn(text: string): Typed | undefined {
  const [, words, equals, value] = TYPED.exec(text) ?? []
  return value === undefined ? undefined : { words, isOfCode: equals !== '', value: value.replace(',', '.') }
}

/** `line` with the number that a person typed for it, when it takes that one. */
function given(line: MenuLine, typed?: Typed): MenuLine | undefined {
  const { code, number } = line
  if (!number || !typed || (number.pattern !== undefined && !new RegExp(number.pattern).test(typed.value))) return undefined
  if (typed.isOfCode ? !isCode(line, typed.words) : !names(line, typed.words)) return undefined
  const { value } = typed
  return { ...line, number: undefined, label: `${calledOf(line)} ${value}`, code: code && `${code}=${value}`, run: (then) => number.run(value, then) }
}

/** One line for the several codes that a person typed, such as `BC=75 B=500`, each of another name: it runs them in turn, each once the one before is done. */
function several(lines: MenuLine[], text: string): MenuLine[] {
  const typed = text.split(/\s+/)
  const found = typed.map((each) => (each.includes('=') ? lines.flatMap((line) => given(line, typedIn(each)) ?? [])[0] : lines.find((line) => isCode(line, each) && !line.number)))
  const all = found.filter((line) => line !== undefined)
  const codes = new Set(typed.map((each) => each.split('=')[0].toLowerCase()))
  if (typed.length < 2 || all.length < typed.length || codes.size < typed.length) return []
  return [{ label: all.map(({ label }) => label).join(', '), run: (then) => all.reduceRight<(() => void) | undefined>((next, line) => () => line.run(next), then)?.() }]
}

/** What the field of a menu is for: a search of its actions, or the number of one. */
type MenuField = { query: string } | { of: MenuLine; text: string }

/** The actions that a person chooses from, with what they typed in its field and the line that the arrows are on. Each change gives a new one. */
export class ActionMenu {
  readonly lines: MenuLine[]
  /** The line that the arrows are on, among those that show. */
  readonly at: number
  private readonly field: MenuField

  constructor(lines: MenuLine[], field: MenuField = { query: '' }, at = 0) {
    this.lines = lines
    this.field = field
    this.at = at
  }

  /** Whether it has a search, so a person can type a number or a line that doesn't show. */
  get isSearched(): boolean {
    return this.lines.length >= LONG || this.lines.some(({ number, isRare }) => number || isRare)
  }

  /** Whether its field takes the number of one action. */
  get takesNumber(): boolean {
    return 'of' in this.field
  }

  /** What stands in its field. */
  get text(): string {
    return 'of' in this.field ? this.field.text : this.field.query
  }

  /** What its field is for. */
  get prompt(): string {
    return 'of' in this.field ? calledOf(this.field.of) : 'Search actions'
  }

  /** The lines that show. For a number, the one that it is for: with that number, or as it is when it needs none. In a search, all but the rare, unless it has no other; else those that take the typed number, then those that the words name, the one of that code first. */
  get shown(): MenuLine[] {
    const { field, lines } = this
    const text = this.text.trim()
    if ('of' in field) {
      if (!text) return field.of.number?.isRequired ? [] : [{ ...field.of, number: undefined }]
      const typed = typedIn(text)
      return [(typed && !typed.words && !typed.isOfCode && given(field.of, typed)) || []].flat()
    }
    if (!text) return lines.some(({ isRare }) => !isRare) ? lines.filter(({ isRare }) => !isRare) : lines
    const named = lines.filter((line) => names(line, text))
    return [...several(lines, text), ...lines.flatMap((line) => given(line, typedIn(text)) ?? []), ...named.filter((line) => isCode(line, text)), ...named.filter((line) => !isCode(line, text))]
  }

  /** What it says when no line shows. */
  get miss(): string {
    const text = this.text.trim()
    if (!this.takesNumber) return `No action matches “${this.text}”`
    return text ? `${this.prompt} doesn't take “${text}”` : 'Type a number'
  }

  typed(text: string): ActionMenu {
    return new ActionMenu(this.lines, 'of' in this.field ? { of: this.field.of, text } : { query: text })
  }

  selecting(at: number): ActionMenu {
    return new ActionMenu(this.lines, this.field, at)
  }

  /** It with the number of `line` in place of the search. */
  asking(line: MenuLine): ActionMenu {
    return new ActionMenu(this.lines, { of: line, text: '' })
  }

  /** It with its search, empty. */
  searching(): ActionMenu {
    return new ActionMenu(this.lines)
  }
}
