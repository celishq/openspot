/** A length a class gives: spacing steps of 4 px, a named gap, or a share of the room. */
export type Length = { steps: number } | 'part' | 'group' | 'line' | 'full' | { share: number }

/** A place or a state that a class prefix such as wide: or dark: names. */
export const VARIANTS = ['sheet', 'card', 'bar', 'float', 'window', 'toast', 'details', 'peek', 'menubar', 'small', 'wide', 'square', 'strip', 'large', 'hover', 'pressed', 'selected', 'focus', 'dark', 'light'] as const
export type Variant = (typeof VARIANTS)[number]

/** What the classes of a part ask for, as the app's Style holds it. */
export interface Look {
  arrangement?: 'column' | 'row' | 'layers' | 'grid'
  hidden?: boolean
  columns?: number
  columnSpan?: number
  rowSpan?: number
  absolute?: boolean
  pins?: ('top' | 'right' | 'bottom' | 'left')[]
  items?: 'start' | 'center' | 'end' | 'stretch'
  justify?: 'start' | 'center' | 'end' | 'between'
  self?: 'start' | 'center' | 'end' | 'stretch'
  padding?: Partial<Record<'top' | 'right' | 'bottom' | 'left', Length>>
  columnGap?: Length
  rowGap?: Length
  width?: Length
  height?: Length
  minWidth?: Length
  maxWidth?: Length
  minHeight?: Length
  grows?: boolean
  shrinks?: boolean
  square?: boolean
  font?: 'title' | 'detail' | 'metric' | 'value' | 'section' | 'heading' | 'lead' | 'display'
  weight?: 'medium' | 'semibold' | 'bold'
  align?: 'left' | 'center' | 'right'
  truncates?: boolean
  fits?: boolean
  uppercase?: boolean
  hidesWords?: boolean
  lines?: number
  tabular?: boolean
  pulses?: boolean
  ink?: 'ink' | 'secondary' | 'accent' | 'good' | 'warn' | 'bad'
  fill?: 'tile' | 'well' | 'track' | 'accent' | 'good' | 'warn' | 'bad' | 'transparent' | { current: number }
  blur?: boolean
  opacity?: number
  corner?: 'card' | 'inner' | 'full' | 'none'
  border?: boolean
  bordersCurrent?: boolean
  clips?: boolean
}

/** A part's look with the looks its prefixed classes add in some places, and the classes it could not read. */
export interface Style {
  base: Look
  variants: { when: Variant[]; look: Look }[]
  named: Set<Variant>
  unknown: string[]
}

const STEPS = new Set(['0', '0.5', '1', '1.5', '2', '2.5', '3', '3.5', '4', '5', '6', '7', '8', '9', '10', '11', '12', '14', '16', '20', '24', '28', '32', '36', '40', '44', '48', '52', '56', '60', '64', '72', '80', '96'])
const FRACTIONS: Record<string, number> = { '1/2': 1 / 2, '1/3': 1 / 3, '2/3': 2 / 3, '1/4': 1 / 4, '3/4': 3 / 4 }

const space = (text: string): Length | undefined =>
  text === 'part' || text === 'inner' ? 'part' : text === 'group' || text === 'section' ? 'group' : STEPS.has(text) ? { steps: Number(text) } : undefined

const size = (text: string): Length | undefined =>
  text === 'full' ? 'full' : text === 'px' ? 'line' : FRACTIONS[text] !== undefined ? { share: FRACTIONS[text] } : STEPS.has(text) ? { steps: Number(text) } : undefined

const count = (text: string) => (/^([1-9]|1[0-2])$/.test(text) ? Number(text) : undefined)

const share = (text: string) => (/^(0|[1-9]\d?|100)$/.test(text) && Number(text) % 5 === 0 ? Number(text) / 100 : undefined)

const FIXED: Record<string, Look> = {
  'flex-row': { arrangement: 'row' }, 'flex-col': { arrangement: 'column' }, grid: { arrangement: 'grid' }, relative: { arrangement: 'layers' },
  absolute: { absolute: true }, 'inset-0': { pins: ['top', 'right', 'bottom', 'left'] }, 'top-0': { pins: ['top'] }, 'right-0': { pins: ['right'] },
  'bottom-0': { pins: ['bottom'] }, 'left-0': { pins: ['left'] }, hidden: { hidden: true }, flex: { hidden: false },
  'items-start': { items: 'start' }, 'items-center': { items: 'center' }, 'items-end': { items: 'end' }, 'items-stretch': { items: 'stretch' },
  'justify-start': { justify: 'start' }, 'justify-center': { justify: 'center' }, 'justify-end': { justify: 'end' }, 'justify-between': { justify: 'between' },
  'self-start': { self: 'start' }, 'self-center': { self: 'center' }, 'self-end': { self: 'end' }, 'self-stretch': { self: 'stretch' },
  grow: { grows: true }, 'shrink-0': { shrinks: false }, 'aspect-square': { square: true },
  'font-title': { font: 'title' }, 'font-detail': { font: 'detail' }, 'font-metric': { font: 'metric' }, 'font-number': { font: 'metric' }, 'font-value': { font: 'value' },
  'font-section': { font: 'section' }, 'font-heading': { font: 'heading' }, 'font-lead': { font: 'lead' },
  'font-subheading': { font: 'lead' }, 'font-display': { font: 'display' },
  'font-medium': { weight: 'medium' }, 'font-semibold': { weight: 'semibold' }, 'font-bold': { weight: 'bold' },
  'text-left': { align: 'left' }, 'text-center': { align: 'center' }, 'text-right': { align: 'right' },
  truncate: { truncates: true }, 'text-fit': { fits: true }, uppercase: { uppercase: true }, 'bg-current': { fill: { current: 1 } }, 'sr-only': { hidesWords: true },
  'tabular-nums': { tabular: true }, 'animate-pulse': { pulses: true }, 'animate-layout': {}, 'overflow-y-auto': {},
  'text-ink': { ink: 'ink' }, 'text-primary': { ink: 'ink' }, 'text-secondary': { ink: 'secondary' }, 'text-accent': { ink: 'accent' }, 'text-good': { ink: 'good' },
  'text-warn': { ink: 'warn' }, 'text-bad': { ink: 'bad' }, 'bg-tile': { fill: 'tile' }, 'bg-well': { fill: 'well' }, 'bg-inset': { fill: 'well' }, 'bg-track': { fill: 'track' }, 'bg-accent': { fill: 'accent' },
  'bg-good': { fill: 'good' }, 'bg-warn': { fill: 'warn' }, 'bg-bad': { fill: 'bad' }, 'bg-transparent': { fill: 'transparent' },
  'backdrop-blur': { blur: true }, 'rounded-card': { corner: 'card' }, 'rounded-inner': { corner: 'inner' }, 'rounded-full': { corner: 'full' },
  'rounded-none': { corner: 'none' }, border: { border: true }, 'border-current': { bordersCurrent: true }, 'overflow-hidden': { clips: true },
}

const SIDES: [string, ('top' | 'right' | 'bottom' | 'left')[]][] = [
  ['p-', ['top', 'right', 'bottom', 'left']], ['px-', ['left', 'right']], ['py-', ['top', 'bottom']],
  ['pt-', ['top']], ['pr-', ['right']], ['pb-', ['bottom']], ['pl-', ['left']],
]

/** The look one class without a prefix gives, or nothing when the app does not know it. */
function lookOf(word: string): Look | undefined {
  if (FIXED[word]) return FIXED[word]
  const after = (prefix: string) => (word.startsWith(prefix) ? word.slice(prefix.length) : undefined)
  const put = <Key extends keyof Look>(key: Key, found: Look[Key] | undefined): Look | undefined => (found === undefined ? undefined : { [key]: found } as Look)
  let rest: string | undefined
  if ((rest = after('gap-x-')) !== undefined) return put('columnGap', space(rest))
  if ((rest = after('gap-y-')) !== undefined) return put('rowGap', space(rest))
  if ((rest = after('gap-')) !== undefined) { const gap = space(rest); return gap && { columnGap: gap, rowGap: gap } }
  for (const [prefix, edges] of SIDES) {
    if ((rest = after(prefix)) === undefined) continue
    const gap = space(rest)
    return gap && { padding: Object.fromEntries(edges.map((edge) => [edge, gap])) }
  }
  if ((rest = after('size-')) !== undefined) { const length = size(rest); return length && { width: length, height: length } }
  if ((rest = after('w-')) !== undefined) return put('width', size(rest))
  if ((rest = after('h-')) !== undefined) return put('height', size(rest))
  if ((rest = after('min-w-')) !== undefined) return put('minWidth', size(rest))
  if ((rest = after('max-w-')) !== undefined) return put('maxWidth', size(rest))
  if ((rest = after('min-h-')) !== undefined) return put('minHeight', size(rest))
  if ((rest = after('grid-cols-')) !== undefined) return put('columns', count(rest))
  if ((rest = after('col-span-')) !== undefined) return put('columnSpan', count(rest))
  if ((rest = after('row-span-')) !== undefined) return put('rowSpan', count(rest))
  if ((rest = after('line-clamp-')) !== undefined) return put('lines', count(rest))
  if ((rest = after('bg-current/')) !== undefined) { const part = share(rest); return part === undefined ? undefined : { fill: { current: part } } }
  if ((rest = after('opacity-')) !== undefined) return put('opacity', share(rest))
  return undefined
}

/** One look laid over another: the later one's keys win, pins add up. */
export function over(first: Look, next: Look): Look {
  const merged: Look = { ...first, ...next }
  if (first.pins || next.pins) merged.pins = [...new Set([...(first.pins ?? []), ...(next.pins ?? [])])]
  if (first.padding || next.padding) merged.padding = { ...first.padding, ...next.padding }
  return merged
}

/** The style the classes of a part give, as the app reads them. */
export function style(classes = ''): Style {
  const read: Style = { base: {}, variants: [], named: new Set(), unknown: [] }
  for (const word of classes.split(/\s+/).filter(Boolean)) {
    const pieces = word.split(':')
    const base = pieces.pop()!
    const prefixes = pieces.filter((piece): piece is Variant => (VARIANTS as readonly string[]).includes(piece))
    const look = prefixes.length === pieces.length ? lookOf(base) : undefined
    if (!look) {
      read.unknown.push(word)
      continue
    }
    if (!prefixes.length) {
      read.base = over(read.base, look)
      continue
    }
    const when = [...new Set(prefixes)].sort()
    const found = read.variants.find((variant) => variant.when.join() === when.join())
    if (found) found.look = over(found.look, look)
    else read.variants.push({ when, look })
    for (const prefix of when) read.named.add(prefix)
  }
  return read
}

const rank = (when: Variant[]) => when.map((variant) => VARIANTS.indexOf(variant)).sort((a, b) => a - b)

/** The look of a style in the places and states given: each variant whose prefixes all hold, the more specific later. */
export function resolved(read: Style, active: Set<Variant>): Look {
  const applied = read.variants.filter((variant) => variant.when.every((prefix) => active.has(prefix))).sort((left, right) => {
    if (left.when.length !== right.when.length) return left.when.length - right.when.length
    const [a, b] = [rank(left.when), rank(right.when)]
    for (let index = 0; index < a.length; index++) if (a[index] !== b[index]) return a[index] - b[index]
    return 0
  })
  return applied.reduce((look, variant) => over(look, variant.look), read.base)
}
