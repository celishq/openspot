import type { Length, Look } from '../style.ts'
import { escaped } from './escaped.ts'
import type { Place } from './part.ts'
import { CARD_RADIUS, lengthOf, PADDING } from './sizes.ts'

const PART = lengthOf('part')
const GROUP = lengthOf('group')

/** The points of each face that a text may shrink from, and the share of it that text-fit keeps at least. */
const FACES = { title: 13, detail: 11, metric: 30, value: 15, section: 13, heading: 24, lead: 15, display: 80 }
const LEAST_FIT = 0.6
const DISPLAY_LINE = 1.193
const NARROW = /[ .,:;'’!|()ijl]/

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

const ALIGN = { start: 'flex-start', center: 'center', end: 'flex-end', stretch: 'stretch' }
const JUSTIFY = { start: 'flex-start', center: 'center', end: 'flex-end', between: 'space-between' }

/** The CSS that places a part in its parent's arrangement. */
export function placed(look: Look, parent: Look['arrangement'], grown = look.grows): string[] {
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

/** The corner of a surface inside the padding of the one around it. */
const inner = (place: Place) => Math.max(place.radius - PADDING, 6)

/** The CSS a part's own look gives it: padding, words, ink, fill, corner and the rest. */
export function own(look: Look, place: Place): string[] {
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
export function fitted(text: string, look: Look): { size: string; css: string[] } | undefined {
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
export function words(look: Look): string[] {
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

/** The CSS that arranges a box's children. */
export function arranged(look: Look): string[] {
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
