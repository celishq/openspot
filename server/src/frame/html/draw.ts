import { escaped } from './escaped.ts'
import { iconSVG } from './icons.ts'
import { type Block, PART_WORDS, value, values } from '../blocks.ts'
import { colourOf, reading } from './number.ts'
import { type Length, type Look, resolved, type Variant } from '../style.ts'
import { lengthOf } from './sizes.ts'
import type { Node, Row, Tree } from '../tree.ts'

/** A card size by its name, in cells of the grid. */
export const SIZES = { small: [1, 1], wide: [2, 1], square: [2, 2], strip: [4, 1], large: [4, 2] } as const
export type Size = keyof typeof SIZES

const CELL = lengthOf('cell')
const COLUMN_GAP = lengthOf('column-gap')
const ROW_GAP = lengthOf('row-gap')
export const PADDING = lengthOf('padding')
const GLYPH_INSET = lengthOf('glyph-inset')
const CONTROL_PADDING = lengthOf('control-padding')
export const LIST_ROW = lengthOf('row')
export const CARD_RADIUS = lengthOf('card-radius')
const PART = lengthOf('part')
const GROUP = lengthOf('group')
const RING_GAP = 0.012

/** The points of each face that a text may shrink from, and the share of it that text-fit keeps at least. */
const FACES = { title: 13, detail: 11, metric: 30, value: 15, section: 13, heading: 24, lead: 15, display: 80 }
const LEAST_FIT = 0.6
const DISPLAY_LINE = 1.193
const NARROW = /[ .,:;'’!|()ijl]/

/** The width and height of a card of a size, in points. */
export const cardSize = (size: Size) => {
  const [columns, rows] = SIZES[size]
  return { width: columns * CELL + (columns - 1) * COLUMN_GAP, height: rows * CELL + (rows - 1) * ROW_GAP }
}

/** The corner of a card: half a cell for a short card narrower than the grid, else the card corner. */
const cardRadius = (size: Size) => (SIZES[size][1] === 1 && SIZES[size][0] < 4 ? CELL / 2 : CARD_RADIUS)

/** A card's corner as the panel draws it: round when it is half the card's height, as a capsule, else a squircle. */
function cardCorner(size: Size): string {
  const radius = cardRadius(size)
  return 2 * radius >= cardSize(size).height ? `border-radius:${px(radius)}` : `border-radius:${px(radius)};corner-shape:squircle`
}

/** What draws the parts that a person can press or change, in place of their still pictures. */
export interface Live {
  button: (node: Node, look: Look) => string
  field: (node: Node, look: Look) => string
  rows: (tree: Tree, look: Look) => string
}

/** Where a frame is drawn: the places and states its classes may name, the corner of the surface around it, and what draws its controls when they work. */
export interface Place {
  active: Set<Variant>
  radius: number
  colour?: string
  live?: Live
}

export const px = (points: number) => `${Math.round(points * 100) / 100}px`

/** A length as CSS, in points of the panel. */
function length(given: Length): string {
  if (given === 'part') return px(PART)
  if (given === 'group') return px(GROUP)
  if (given === 'line') return px(1)
  if (given === 'full') return '100%'
  if ('share' in given) return `${Math.round(given.share * 10000) / 100}%`
  return px(given.steps * 4)
}

/** The colour a tone such as good or bad gives its words. */
export const toneColour = (tone?: string) => (tone === 'good' || tone === 'warn' || tone === 'bad' ? colourOf(tone) : undefined)

const ALIGN = { start: 'flex-start', center: 'center', end: 'flex-end', stretch: 'stretch' }
const JUSTIFY = { start: 'flex-start', center: 'center', end: 'flex-end', between: 'space-between' }

/** Whether a part grows: as its classes or its grow= say, else when it is a list, a box of text or a spot's own view. */
function grows(node: Node, look: Look): boolean {
  if (look.grows !== undefined) return look.grows
  if (value(node.block, 'grow') !== undefined) return value(node.block, 'grow') === 'true'
  return node.kind === 'items' || (node.kind === 'field' && fieldLook(node.block) === 'multiline') || (!PART_WORDS.has(node.kind) && !look.height && !look.square)
}

/** The CSS that places a part in its parent's arrangement. */
function placed(look: Look, parent: Look['arrangement'], grown = look.grows): string[] {
  const css: string[] = []
  if (look.absolute) {
    css.push('position:absolute')
    for (const pin of look.pins ?? []) css.push(`${pin}:0`)
  } else if (parent === 'row') {
    css.push(grown ? 'flex:1 1 0' : 'flex:0 1 auto', 'min-width:0')
  } else if (parent !== 'grid') {
    css.push(grown ? 'flex:1 1 auto' : 'flex:0 1 auto', 'min-height:0')
  }
  if (look.shrinks === false) css.push('flex-shrink:0')
  if (look.columnSpan) css.push(`grid-column:span ${look.columnSpan}`)
  if (look.rowSpan) css.push(`grid-row:span ${look.rowSpan}`)
  if (look.self) css.push(`align-self:${ALIGN[look.self]}`)
  if (look.width) css.push(`width:${length(look.width)}`)
  if (look.height) css.push(`height:${length(look.height)}`)
  if (look.minWidth) css.push(`min-width:${length(look.minWidth)}`)
  if (look.maxWidth) css.push(`max-width:${length(look.maxWidth)}`)
  if (look.minHeight) css.push(`min-height:${length(look.minHeight)}`)
  if (look.square && parent === 'row' && !look.width && !look.height) css.push('height:100%')
  if (look.square) css.push('aspect-ratio:1')
  return css
}

/** The CSS a part's own look gives it: padding, words, ink, fill, corner and the rest. */
function own(look: Look, place: Place): string[] {
  const css: string[] = []
  for (const [edge, given] of Object.entries(look.padding ?? {})) css.push(`padding-${edge}:${length(given)}`)
  if (look.ink) css.push(`color:var(--f-${look.ink})`)
  if (look.align) css.push(`text-align:${look.align}`, `--f-align:${look.align}`)
  if (look.opacity !== undefined) css.push(`opacity:${look.opacity}`)
  if (look.clips) css.push('overflow:hidden')
  const radius = look.corner === 'card' ? px(CARD_RADIUS) : look.corner === 'inner' ? px(inner(place)) : look.corner === 'full' ? '999px' : undefined
  if (radius) css.push(`border-radius:${radius}`)
  if (look.corner === 'card' || look.corner === 'inner') css.push('corner-shape:squircle')
  if (look.fill) {
    const fill = typeof look.fill === 'object'
      ? `color-mix(in srgb, ${place.colour ?? 'var(--f-ink)'} ${look.fill.current * 100}%, transparent)`
      : look.fill === 'tile' ? 'var(--f-tile)' : look.fill === 'well' ? 'var(--f-well)' : look.fill === 'transparent' ? 'transparent' : `var(--f-${look.fill})`
    css.push(`background:${fill}`)
    if (!look.ink && (look.fill === 'good' || look.fill === 'warn' || look.fill === 'bad')) css.push('color:var(--f-on-tone)')
  }
  if (look.border) css.push(`box-shadow:inset 0 0 0 1px ${look.bordersCurrent ? place.colour ?? 'currentColor' : 'var(--f-track)'}`)
  if (look.blur) css.push('backdrop-filter:blur(20px)', '-webkit-backdrop-filter:blur(20px)')
  return css
}

/** About how many ems wide a text is on one line, a little over rather than under. */
const ems = (text: string) => [...text].reduce((sum, letter) => sum + (NARROW.test(letter) ? 0.32 : 0.62), 0)

/** The size of a text that shrinks to its room, with the CSS that makes its part the room: the display face by its height and width, and text-fit by the width of its lines. */
function fitted(text: string, look: Look): { size: string; css: string[] } | undefined {
  const lines = look.truncates ? 1 : look.lines
  const face = FACES[look.font ?? 'title']
  const wide = Math.max(ems(text), 1)
  const tall = look.font === 'display' && look.height !== undefined
  const css = [`container-type:${tall ? 'size' : 'inline-size'}`, look.width ? '' : `width:min(${px(wide * face)},100%)`]
  const share = (count: number) => `${Math.round((count * 10000) / wide) / 100}cqi`
  if (look.fits && lines) return { size: `clamp(${px(face * LEAST_FIT)},${share(lines)},${px(face)})`, css }
  if (look.font !== 'display') return undefined
  return { size: `min(${px(face)},${tall ? `${Math.round(10000 / DISPLAY_LINE) / 100}cqb,` : ''}${share(1)})`, css }
}

/** The class names that carry a part's words: its face, weight and how its lines end. */
function words(look: Look): string[] {
  const names: string[] = []
  if (look.font) names.push(`f-font-${look.font}`)
  if (look.weight) names.push(`f-${look.weight}`)
  if (look.truncates) names.push('f-truncate')
  if (look.lines) names.push(`f-clamp f-clamp-${look.lines}`)
  if (look.uppercase) names.push('f-upper')
  if (look.tabular) names.push('f-tabular')
  if (look.pulses) names.push('f-pulse')
  return names
}

/** The corner of a surface inside the padding of the one around it. */
const inner = (place: Place) => Math.max(place.radius - PADDING, 6)

/** The CSS that arranges a box's children. */
function arranged(look: Look): string[] {
  if (look.arrangement === 'grid') {
    const gaps = [look.rowGap && `row-gap:${length(look.rowGap)}`, look.columnGap && `column-gap:${length(look.columnGap)}`].filter(Boolean) as string[]
    return ['display:grid', `grid-template-columns:repeat(${look.columns ?? 1},minmax(0,1fr))`, 'grid-auto-rows:minmax(0,auto)', ...gaps, look.items ? `align-items:${ALIGN[look.items]}` : '']
  }
  const row = look.arrangement === 'row'
  const gap = row ? look.columnGap : look.rowGap
  return [
    'display:flex', `flex-direction:${row ? 'row' : 'column'}`, gap ? `gap:${length(gap)}` : '',
    `align-items:${ALIGN[look.items ?? 'stretch']}`, look.justify ? `justify-content:${JUSTIFY[look.justify]}` : '',
  ]
}

export const attrs = (classes: string[], css: string[]) => {
  const names = classes.filter(Boolean).join(' ')
  const style = css.filter(Boolean).join(';')
  return `${names ? ` class="${names}"` : ''}${style ? ` style="${escaped(style)}"` : ''}`
}

export const icon = (name?: string, classes = 'f-icon') => (name ? `<span class="${classes}">${iconSVG(name)}</span>` : '')

/** A picture: a file the site serves with the store, or an icon. */
const picture = (name?: string, isLive = false) => (name?.startsWith('/store/') || (isLive && name?.startsWith('https://')) ? `<img src="${escaped(name)}" alt="" loading="lazy">` : icon(name))

/** A title over a detail, as the app's words of a part draw them. */
export function titled(block: Block, colour?: string, size?: string): string {
  const title = value(block, 'title') ?? (block.fields[0].key === 'text' ? value(block, 'value') : undefined)
  const detail = value(block, 'detail')
  const tone = toneColour(value(block, 'tone'))
  const titleColour = detail === undefined ? tone ?? colour : colour
  const css = [titleColour && `color:${titleColour}`, size && `font-size:${size}`].filter(Boolean).join(';')
  const head = title === undefined ? '' : `<span class="f-title"${css ? ` style="${css}"` : ''}>${escaped(title)}</span>`
  const foot = detail === undefined ? '' : `<span class="f-detail"${tone ?? colour ? ` style="color:${tone ?? `color-mix(in srgb, ${colour} 70%, transparent)`}"` : ''}>${escaped(detail)}</span>`
  return `<span class="f-words">${head}${foot}</span>`
}

/** A switch drawn on or off. */
export const toggle = (on: boolean, mini: boolean) => `<span class="f-switch${on ? ' f-on' : ''}${mini ? ' f-mini' : ''}"></span>`

/** A number's words with its unit in the secondary ink. */
function figure(text: string, unit?: string): string {
  const at = unit ? text.lastIndexOf(unit) : -1
  if (!unit || at < 0) return escaped(text)
  return `${escaped(text.slice(0, at))}<span class="f-unit">${escaped(unit)}</span>${escaped(text.slice(at + unit.length))}`
}

/** The parts of a meter: a share of the whole each, in its colour. */
function meter(read: ReturnType<typeof reading>, tint: string) {
  if (read.parts.length > 1) return read.parts.map((part) => ({ from: part.from, to: part.from + part.share, colour: part.colour ? `color-mix(in srgb, ${part.colour} ${part.strength * 100}%, transparent)` : tint }))
  return read.fill === undefined ? [] : [{ from: 0, to: read.fill, colour: read.parts[0]?.colour ?? tint }]
}

/** A ring of a meter's parts around a track, each arc a share of the circle with a gap before the next. */
function ring(parts: { from: number; to: number; colour: string }[]): string {
  const share = (amount: number) => Math.round(amount * 10000) / 100
  const arcs = parts.map((part) => {
    const to = parts.length > 1 ? Math.max(part.from, part.to - RING_GAP) : part.to
    return `<circle class="f-arc" pathLength="100" stroke="${part.colour}" stroke-dasharray="${share(Math.max(to - part.from, 0))} 100" stroke-dashoffset="-${share(part.from)}"${parts.length > 1 ? '' : ' stroke-linecap="round"'} cx="50%" cy="50%" r="50%"/>`
  }).join('')
  return `<svg class="f-ring"><circle class="f-track" cx="50%" cy="50%" r="50%"/>${arcs}</svg>`
}

/** The bars of a series, the newest at the right and full, the older ones faded. */
export function trend(points: (number | undefined)[], colour: string): string {
  const bars = points.slice(-40).map((point, index, shown) => point === undefined ? '<i class="f-gap"></i>'
    : `<i style="height:max(${point * 100}%,3px);background:${colour};opacity:${index === shown.length - 1 ? 1 : 0.4}"></i>`).join('')
  return `<span class="f-trend">${bars}</span>`
}

/** A number part as a stat, a ring, a bar, a list or a series. */
function number(node: Node, height?: number): string {
  const read = reading(node.block)
  const tint = toneColour(value(node.block, 'tone')) ?? 'var(--f-ink)'
  const title = value(node.block, 'title')
  const detail = value(node.block, 'detail')
  const label = title ? `<span class="f-small">${escaped(title)}</span>` : ''
  const shown = figure(read.text, read.unit)
  const parts = meter(read, tint)
  const colourBar = colourOf(value(node.block, 'color')?.split(',')[0])
  if (read.series) {
    return `<span class="f-number f-series">${label}<span class="f-metric">${shown}</span>${detail ? `<span class="f-detail">${escaped(detail)}</span>` : ''}${trend(read.scaled, tint)}</span>`
  }
  if (read.look === 'ring') {
    const named = (where: string) => (title ? `<span class="f-small f-ring-${where}">${escaped(title)}</span>` : '')
    return `<span class="f-number f-ringed">${named('head')}<span class="f-ring-face"><span class="f-ring-disc">${ring(parts)}<span class="f-ring-value"><span class="f-figure">${shown}</span>${detail ? `<span class="f-small">${escaped(detail)}</span>` : ''}</span></span></span>${named('foot')}</span>`
  }
  if (read.look === 'bar') {
    const line = `<span class="f-bar">${parts.map((part, index) => `<i style="left:${part.from * 100}%;width:calc(${(part.to - part.from) * 100}%${parts.length > 1 && index < parts.length - 1 ? ' - var(--f-bar-gap)' : ''});background:${part.colour}"></i>`).join('')}</span>`
    const headed = title !== undefined || read.text !== ''
    const head = headed ? `<span class="f-bar-head">${label}<span class="f-grow"></span><span class="f-value">${shown}</span></span>` : ''
    const toned = toneColour(value(node.block, 'tone'))
    const under = detail ? `<span class="f-detail f-bar-detail${headed ? ' f-after-head' : ''}"${toned ? ` style="color:${toned}"` : ''}>${escaped(detail)}</span>` : ''
    return `<span class="f-number f-barred"><span class="f-bar-line">${head}${line}</span>${under}</span>`
  }
  if (read.look === 'list') {
    return `<span class="f-number f-listed">${read.parts.map((part, index) => `<span class="f-list-line"><i style="background:${parts[index]?.colour ?? tint}"></i><span class="f-list-title">${escaped(part.title ?? '')}</span><span class="f-grow"></span><span class="f-tabular f-secondary">${escaped(part.text)}</span></span>`).join('')}</span>`
  }
  const size = title === undefined && height ? Math.round(height * 0.8) : 28
  const fit = Math.round(10000 / (Math.max(read.text.length, 1) * 0.62)) / 100
  const stat = `<span class="f-stat" style="font-size:max(${size / 2}px,min(${size}px,${fit}cqi))">${shown}</span>${title ? `<span class="f-detail">${escaped(title)}</span>` : ''}`
  return `<span class="f-number f-stated">${colourBar ? `<i class="f-colour-bar" style="background:${colourBar}"></i>` : ''}<span class="f-words">${stat}</span></span>`
}

/** The look of a control a part's fill or corner asks for: a tile, a chip, a strong button or a bare line. */
export function controlLook(look: Look): 'tile' | 'chip' | 'strong' | 'bare' | undefined {
  if (look.fill === 'accent') return 'strong'
  if (look.fill === 'tile') return 'tile'
  if (look.fill === 'transparent') return 'bare'
  return look.corner === 'full' ? 'chip' : undefined
}

/** A line of a part: an icon, a title, a detail at the far side, and a control at the end. */
export function line(block: Block, end = ''): string {
  const iconName = value(block, 'icon')
  const title = value(block, 'title')
  const detail = value(block, 'detail')
  return `<span class="f-line">${iconName ? icon(iconName, 'f-icon f-secondary f-symbol') : ''}${title ? `<span class="f-title f-truncate">${escaped(title)}</span>` : ''}<span class="f-grow"></span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}${end}</span>`
}

/** Whether a button is a round icon: it has an icon, no words to show and a full corner. */
export const isRound = (block: Block, look: Look) => (value(block, 'title') === undefined || look.hidesWords) && look.corner === 'full' && value(block, 'icon') !== undefined

/** Whether a button is a bar across its room: it has a strong or a toned fill, or it grows with no look of its own. */
export function isFilled(node: Node, look: Look): boolean {
  if (node.kind !== 'button' || node.children.length || isRound(node.block, look)) return false
  return look.fill === 'accent' || toneOf(look) !== undefined || (controlLook(look) === undefined && node.style.base.grows === true)
}

/** The tone a part is filled with. */
export const toneOf = (look: Look) => (look.fill === 'good' || look.fill === 'warn' || look.fill === 'bad' ? look.fill : undefined)

/** How far a box of nothing but filled buttons reaches past the side padding of its card, so the bars keep one distance to every edge. */
function reach(tree: Tree, node: Node, place: Place): number {
  const bars = node.kind === 'box' && node.children.length > 0 && node.children.every((key) => {
    const child = tree.nodes.get(key)!
    return isFilled(child, resolved(child.style, new Set(['card'])))
  })
  return bars && !place.active.has('small') ? GLYPH_INSET : 0
}

/** A button: a round icon, a bar across its room or a chip of words, as the app draws it on a card. */
function button(node: Node, look: Look): string {
  const block = node.block
  const title = value(block, 'title')
  const iconName = value(block, 'icon')
  const kind = controlLook(look)
  const label = title ?? node.id.charAt(0).toUpperCase() + node.id.slice(1)
  if (isRound(block, look)) return `<span class="f-round${kind === 'bare' ? ' f-bare' : ''}" title="${escaped(label)}">${icon(iconName)}</span>`
  if (isFilled(node, look)) {
    const tone = toneOf(look)
    return `<span class="f-filled${kind === 'strong' ? ' f-strong' : ''}"${tone ? ` style="background:var(--f-${tone});color:var(--f-on-tone)"` : ''}>${escaped(label)}</span>`
  }
  return `<span class="f-center"><span class="f-chip-button">${escaped(label)}</span></span>`
}

/** A switch: words and a mini switch, or a tick. */
function switchPart(node: Node, place: Place): string {
  const block = node.block
  const on = value(block, 'value') === 'true'
  if (fieldLook(block) === 'tick') {
    const ink = place.colour ? ` style="color:${place.colour}"` : ''
    const mark = on ? `<span class="f-tick-check"${ink}>${icon('checkmark')}</span>` : `<i class="f-tick-ring"${ink}></i>`
    return `<span class="f-tick-line${on ? ' f-on' : ''}"><span class="f-tick-mark">${mark}</span>${titled(block)}</span>`
  }
  const iconName = value(block, 'icon')
  const hasWords = value(block, 'title') !== undefined || value(block, 'detail') !== undefined
  return `<span class="f-card-switch">${hasWords ? `${iconName ? icon(iconName, 'f-glyph') : ''}${titled(block)}<span class="f-grow"></span>` : ''}${toggle(on, true)}</span>`
}

/** A choice: its chosen option with a chevron, or swatches. */
function choice(node: Node): string {
  const block = node.block
  const chosen = value(block, 'value')
  const options = block.children.filter((child) => child.fields[0].key === 'option').map((child) => ({ id: value(child, 'value') ?? child.fields[0].value, title: value(child, 'title') ?? child.fields[0].value, colour: value(child, 'color') }))
  if (fieldLook(block) === 'swatches') {
    const colours = options.some((option) => option.colour) ? options.map((option) => option.colour ?? '') : values(block, 'color')
    return `<span class="f-swatches">${colours.map((colour) => `<i class="${colour === chosen ? 'f-on' : ''}" style="background:${colourOf(colour) ?? 'var(--f-ink)'}"></i>`).join('')}</span>`
  }
  const picked = options.find((option) => option.id === chosen) ?? options[0]
  const menu = `<span class="f-menu">${escaped(picked?.title ?? value(block, 'title') ?? '')}<span class="f-chevron">⌃⌄</span></span>`
  return `<span class="f-center">${menu}</span>`
}

/** The look a field asks for: its variant, else its type, such as slider, tick, bool, choice or shortcut. */
export const fieldLook = (block: Block) => value(block, 'variant') ?? value(block, 'type')

/** A field: a slider, a key, a switch, a menu, or a box of text with its value or its placeholder. */
function field(node: Node, place: Place): string {
  const block = node.block
  const type = fieldLook(block)
  if (type === 'bool' || type === 'tick') return switchPart(node, place)
  if (type === 'choice' || type === 'swatches') return choice(node)
  if (type === 'slider') {
    const low = Number(value(block, 'min') ?? 0)
    const high = Number(value(block, 'max') ?? 100)
    const level = Number(value(block, 'value') ?? low)
    const share = high > low ? Math.min(Math.max((level - low) / (high - low), 0), 1) : 0
    return line(block, `<span class="f-slider"><i style="width:${share * 100}%"></i><b style="left:${share * 100}%"></b></span>`)
  }
  if (type === 'hotkey' || type === 'shortcut') return line(block, `<span class="f-key">${escaped(value(block, 'value') ?? '')}</span>`)
  const text = value(block, 'value')
  const multiline = type === 'multiline'
  return `<span class="f-field${multiline ? ' f-multiline' : ''}">${text ? escaped(text) : `<span class="f-secondary">${escaped(value(block, 'placeholder') ?? value(block, 'title') ?? '')}</span>`}</span>`
}

/** The rows of a list, each a line on a tile with its picture, its words and its value, under its group's title. */
function rows(given: Row[]): string {
  let section: string | undefined
  const pinned = (pin?: string) => given.filter((row) => value(row.block, 'pin') === pin)
  const [top, bottom] = [pinned('top'), pinned('bottom')]
  const middle = given.filter((row) => !top.includes(row) && !bottom.includes(row))
  const list = [...top, ...middle, ...bottom]
  const apart = bottom.length && middle.length ? list.length - bottom.length : -1
  return `<div class="f-rows">${list.map(({ block, section: group }, index) => {
    const rule = index === apart ? '<i class="f-pin-rule"></i>' : ''
    const head = group && group !== section ? `<span class="f-section">${escaped(group)}</span>` : ''
    section = group
    const kind = block.fields[0].key
    const valueText = value(block, 'value')
    const tone = value(block, 'tone')
    const dot = toneColour(tone) ? `<i class="f-tone-dot" style="background:${toneColour(tone)}"></i>` : ''
    const picture = value(block, 'icon') ? `<span class="f-row-icon">${icon(value(block, 'icon'))}${dot}</span>` : ''
    let end = ''
    if (kind === 'switch') end = toggle(valueText === 'true', false)
    else if (kind === 'number' || kind === 'series') {
      const read = reading(block)
      end = read.series ? `<span class="f-row-trend">${trend(read.scaled, toneColour(tone) ?? 'var(--f-ink)')}</span>` : `<span class="f-value"${toneColour(tone) ? ` style="color:${toneColour(tone)}"` : ''}>${escaped(read.text)}</span>`
    } else if (valueText === 'true') end = '<span class="f-check">✓</span>'
    else if (valueText && valueText !== 'false') end = `<span class="f-value">${escaped(valueText)}</span>`
    const title = value(block, 'title') ?? (kind === 'text' ? value(block, 'value') : undefined) ?? ''
    const detail = value(block, 'detail')
    return `${rule}${head}<span class="f-row">${picture}<span class="f-words"><span class="f-title f-truncate">${escaped(title)}</span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${end}</span>`
  }).join('')}</div>`
}

/** The natural height of a part whose content fills the room it gets, such as a number or a picture. */
const natural: Record<string, number> = { number: LIST_ROW, series: LIST_ROW, picture: CELL, items: LIST_ROW, icon: 24 }

/** The words that say a part works only in the Mac app. */
export const MAC_WORDS = 'Needs the Mac app'

/** The heading of a guide and the line under it. */
const guideHead = (block: Block) =>
  [['title', 'f-font-heading'], ['detail', 'f-secondary']].map(([key, face]) => (value(block, key) ? `<p class="${face}">${escaped(value(block, key)!)}</p>` : '')).join('')

/** The mark by which a page finds the part again when the frame changes; a still picture needs none. */
const keyed = (node: Node, place: Place) => (place.live ? ` data-key="${escaped(node.id)}"` : '')

/** One part of the tree, with the parts inside it, or nothing where its classes hide it. */
export function part(tree: Tree, node: Node, place: Place, parent: Look['arrangement'], room?: number): string {
  const look = resolved(node.style, place.active)
  if (look.hidden) return ''
  const colour = colourOf(value(node.block, 'color')?.split(',')[0]) ?? place.colour
  const here = { ...place, colour }
  const drawn = isFilled(node, look) || (place.live && node.kind === 'button' && !node.children.length) ? { ...look, fill: undefined, corner: undefined } : look
  const css = [...placed(look, parent, grows(node, look)), ...own(drawn, here)]
  const classes = ['f-part', `f-kind-${node.kind}`, ...words(look)]
  const fixed = look.height && typeof look.height === 'object' && 'steps' in look.height ? look.height.steps * 4 : undefined
  if (node.kind === 'box' || (node.kind === 'button' && node.children.length)) {
    const past = reach(tree, node, place)
    css.push(...arranged(look), 'position:relative', past ? `margin-inline:-${px(past)}` : '')
    const children = tree.stack === node.id ? node.children.filter((key) => tree.nodes.get(key)!.kind === 'box').slice(0, 1) : node.children
    const inside = children.map((key) => part(tree, tree.nodes.get(key)!, here, look.arrangement ?? 'column')).join('')
    const isGuide = place.live !== undefined && value(node.block, 'role') === 'guide'
    const head = isGuide ? guideHead(node.block) : ''
    if (isGuide) classes.push('w-guide')
    const pressed = place.live && (node.kind === 'button' || value(node.block, 'selectable') === 'true')
    return pressed ? `<button type="button"${keyed(node, place)} data-press="${escaped(node.id)}"${attrs(classes, css)}>${inside}</button>` : `<div${keyed(node, place)}${attrs(classes, css)}>${head}${inside}</div>`
  }
  if (natural[node.kind] !== undefined && parent !== 'grid' && !look.height && !grows(node, look) && !look.square) {
    css.push(`height:${px(natural[node.kind])}`)
  }
  let content: string
  switch (node.kind) {
    case 'text':
    case 'item': {
      const fit = fitted(value(node.block, 'value') ?? value(node.block, 'title') ?? '', look)
      if (fit) css.push(...fit.css)
      content = `${value(node.block, 'icon') ? icon(value(node.block, 'icon'), 'f-icon f-secondary f-symbol') : ''}${titled(node.block, look.ink ? undefined : colourOf(value(node.block, 'color')?.split(',')[0]), fit?.size)}`
      classes.push('f-text')
      break
    }
    case 'icon':
      content = icon(value(node.block, 'value') ?? value(node.block, 'icon'))
      break
    case 'picture':
      content = `<span class="f-picture${look.width ? ' f-fits' : ''}">${picture(value(node.block, 'value') ?? value(node.block, 'icon'), place.live !== undefined)}</span>`
      break
    case 'button':
      content = place.live?.button(node, look) ?? button(node, look)
      break
    case 'switch':
      content = place.live?.field(node, look) ?? switchPart(node, here)
      break
    case 'choice':
      content = place.live?.field(node, look) ?? choice(node)
      break
    case 'field':
      content = place.live?.field(node, look) ?? field(node, here)
      break
    case 'number':
    case 'series':
      content = number(node, fixed ?? room)
      break
    case 'items':
      content = place.live?.rows(tree, look) ?? rows(tree.rows)
      break
    default:
      content = place.live ? `<span class="f-detail">${MAC_WORDS}</span>` : ''
      classes.push('f-view')
  }
  const isPressed = place.live && value(node.block, 'selectable') === 'true'
  return isPressed ? `<button type="button"${keyed(node, place)} data-press="${escaped(node.id)}"${attrs(classes, css)}>${content}</button>` : `<div${keyed(node, place)}${attrs(classes, css)}>${content}</div>`
}

/** The padding a card gives a frame, wider at the sides but on the smallest card. */
function cardPadding(size: Size): Look['padding'] {
  const end = { steps: (size === 'small' ? CONTROL_PADDING : PADDING) / 4 }
  const side = size === 'small' ? end : { steps: (PADDING + GLYPH_INSET) / 4 }
  return { top: end, right: side, bottom: end, left: side }
}

/** The root of a frame's tree laid out as its classes ask, with its own padding over that of the card. */
export function root(tree: Tree, place: Place, padding: Look['padding'], room?: number): string {
  const written = resolved(tree.style, place.active)
  const look = { ...written, padding: { ...padding, ...written.padding } }
  if (look.hidden) return ''
  const css = [...arranged(look), ...own(look, place), 'position:relative', 'width:100%', 'height:100%']
  return `<div${attrs(['f-root', ...words(look)], css)}>${tree.children.map((key) => part(tree, tree.nodes.get(key)!, place, look.arrangement ?? 'column', room)).join('')}</div>`
}

/** A frame drawn on a card of a size, as the panel's grid shows it, solid while active. */
export function card(tree: Tree, size: Size, active = false): string {
  const { width, height } = cardSize(size)
  const radius = cardRadius(size)
  const padding = size === 'small' ? CONTROL_PADDING : PADDING
  const place: Place = { active: new Set(['card', size]), radius }
  const style = `width:${px(width)};height:${px(height)};${cardCorner(size)}`
  return `<div class="f-surface f-card${active ? ' f-solid' : ''}" style="${style}">${root(tree, place, cardPadding(size), height - 2 * padding)}</div>`
}

/** A card of a size its frame does not draw: the spot's glyph, with its title and detail beside or below it, solid while active. */
export function glyphCard(head: { icon: string; title: string; detail: string }, size: Size, active = false): string {
  const { width, height } = cardSize(size)
  const glyph = icon(head.icon, 'f-glyph')
  const words = `<span class="f-words"><span class="f-title">${escaped(head.title)}</span>${head.detail ? `<span class="f-detail">${escaped(head.detail)}</span>` : ''}</span>`
  const content = size === 'small' ? glyph : SIZES[size][1] > 1 ? `${glyph}<span class="f-grow"></span>${words}` : `${glyph}${words}`
  const style = `width:${px(width)};height:${px(height)};${cardCorner(size)};padding:${px(PADDING)}`
  return `<div class="f-surface f-card f-undrawn${active ? ' f-solid' : ''} f-undrawn-${SIZES[size][1] > 1 ? 'column' : size === 'small' ? 'small' : 'row'}" style="${style}">${content}</div>`
}
