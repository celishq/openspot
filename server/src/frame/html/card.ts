import type { Look } from '../style.ts'
import type { Tree } from '../tree.ts'
import { px } from './css.ts'
import { escaped } from './escaped.ts'
import { type Place, root } from './part.ts'
import { CARD_RADIUS, CELL, GLYPH_INSET, lengthOf, PADDING } from './sizes.ts'
import { icon } from './words.ts'

const COLUMN_GAP = lengthOf('column-gap')
const ROW_GAP = lengthOf('row-gap')
const CONTROL_PADDING = lengthOf('control-padding')

/** A card size by its name, in cells of the grid. */
export const SIZES = { small: [1, 1], wide: [2, 1], square: [2, 2], strip: [4, 1], large: [4, 2] } as const
export type Size = keyof typeof SIZES

/** The width and height of a card of a size, in points. */
export const cardSize = (size: Size) => {
  const [columns, rows] = SIZES[size]
  return { width: columns * CELL + (columns - 1) * COLUMN_GAP, height: rows * CELL + (rows - 1) * ROW_GAP }
}

/** The corner of a card: half a cell for a short card narrower than the grid, else the card corner. */
export const cardRadius = (size: Size) => (SIZES[size][1] === 1 && SIZES[size][0] < 4 ? CELL / 2 : CARD_RADIUS)

/** A card's corner as the panel draws it: round when it is half the card's height, as a capsule, else a squircle. */
function cardCorner(size: Size): string {
  const radius = cardRadius(size)
  return 2 * radius >= cardSize(size).height ? `border-radius:${px(radius)}` : `border-radius:${px(radius)};corner-shape:squircle`
}

/** The padding a card gives a frame, wider at the sides but on the smallest card. */
function cardPadding(size: Size): Look['padding'] {
  const end = { steps: (size === 'small' ? CONTROL_PADDING : PADDING) / 4 }
  const side = size === 'small' ? end : { steps: (PADDING + GLYPH_INSET) / 4 }
  return { top: end, right: side, bottom: end, left: side }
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
