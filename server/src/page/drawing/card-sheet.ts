import { Copy } from './copy.ts'
import { Glass } from './glass.ts'
import { type Box, boxOf, faded, laidSize, play } from './play.ts'
import type { End } from './runs.ts'
import type { Timing } from './spring.ts'

/** The part of the way in which a card's face leaves, where what the sheet holds begins to come, also under a face that the card draws itself, and how soon that is clear. */
const CARD_SHARE = 0.5
const CONTENT_START = 0.2
const DRAWN_START = 0.3
const CONTENT_SOFTNESS = 4

/** A card that becomes a sheet, or that a sheet goes back into, with its place and a copy of its face, which goes from one corner of the sheet to the next. */
export type CardSheet = { card: Element; copy: Copy; from: Box; way: { x: number; y: number }[]; end: End }

/** What is so at the card and what is so at the sheet, in the order of the way to `end`. */
const ordered = <Each>(end: End, atCard: Each, atSheet: Each): [Each, Each] => (end === 'shown' ? [atCard, atSheet] : [atSheet, atCard])

/** Shows `part` by how near the sheet is, from 0 at the card to 1. */
const fade = (part: Element, opacity: (progress: number) => number, time: Timing, end: End) => play(part, faded((share) => opacity(end === 'shown' ? share : 1 - share)), time, true)

const ease = (share: number) => {
  const at = Math.min(Math.max(share, 0), 1)
  return at * at * (3 - 2 * at)
}
const faceOpacity = (progress: number) => 1 - ease(progress / CARD_SHARE)
/** How much of what the sheet holds shows as it opens, as it closes, and both ways when the card draws a face of its own. */
const arriving = (progress: number) => 1 - (1 - ease((progress - CONTENT_START) / (1 - CONTENT_START))) ** (1 / CONTENT_SOFTNESS)
const leaving = (progress: number) => progress
const overDrawn = (progress: number) => Math.max((progress - DRAWN_START) / (1 - DRAWN_START), 0)

/** Whether `one` says just what `other` says, with no word of it cut. */
const saysSame = (one: HTMLElement, other: HTMLElement) => one.innerHTML === other.innerHTML && other.scrollWidth <= other.clientWidth

/** A copy of what `card` shows, in its place over the page. */
export function copyOf(card: HTMLElement, { x, y, width }: Box): Copy {
  const own = laidSize(card).width || width
  return new Copy('card', card).lay({ left: `${x}px`, top: `${y}px`, width: `${own}px`, scale: `${width / own}` })
}

/** Turns the face of a card into the sheet, or back. The icon and the words of a card with no drawing of its own travel to those of the sheet as one header; the rest fades, and a button shows once the glass reaches it and the face of the card has gone. */
export function cross(sheet: HTMLElement, time: Timing, to: Box, { card, copy, from, way, end }: CardSheet): Animation[] {
  const reached = (part: Element) => {
    const { x, width } = boxOf(part)
    return (progress: number) => Math.min(1 - faceOpacity(progress), Math.max((from.width + (to.width - from.width) * progress - (x - to.x + width / 2)) / (width / 2), 0))
  }
  const isHeader = copy.part.querySelector('.f-undrawn') !== null
  const content = isHeader ? (end === 'shown' ? arriving : leaving) : overDrawn
  const [head, ...rest] = sheet.children
  const [lead, words, ...others] = head.children
  const own = [lead, ...words.children] as HTMLElement[]
  const its = isHeader ? ['.f-glyph', '.f-title', '.f-detail'].map((at) => copy.part.querySelector<HTMLElement>(at)) : []
  const pairs = own.map((part, at) => [part, its[at]] as const)
  const left = isHeader ? [...copy.part.querySelectorAll('.f-glyph, .f-title, .f-detail, .f-tone-dot, .f-undrawn > :not(.f-glyph, .w-glyph, .f-words)')].filter((part) => !pairs.some(([, other]) => other === part)) : [...copy.part.children]
  const accent = getComputedStyle(sheet).getPropertyValue('--f-accent')
  const isRinged = card.matches('.w-chosen') && matchMedia('(hover: hover)').matches
  const ring = [{ outlineColor: accent }, { outlineColor: 'transparent', offset: CARD_SHARE }, { outlineColor: 'transparent' }]
  const carried = pairs.flatMap(([part, other]) => (other ? carry(part, other, time, to, from, end) : [fade(part, content, time, end)]))
  return [
    ...carried,
    play(copy.part, way.map(({ x, y }) => ({ translate: `${x}px ${y}px` })), time, true),
    ...left.map((part) => fade(part, faceOpacity, time, end)),
    ...others.map((part) => fade(part, part.matches('button') ? reached(part) : content, time, end)),
    ...rest.map((part) => fade(part, content, time, end)),
    ...(isRinged ? new Glass(sheet).rings.map((edge) => play(edge, end === 'shown' ? ring : [{ outlineColor: 'transparent' }, { outlineColor: 'transparent', offset: 1 - CARD_SHARE }, { outlineColor: accent }], time, true)) : []),
  ]
}

/** Moves `part` of the sheet and the card's `other` between their two places as one. What both say stays, and what differs gives way to the other. */
function carry(part: HTMLElement, other: HTMLElement, time: Timing, to: Box, from: Box, end: End): Animation[] {
  const [on, off] = [boxOf(part), boxOf(other)]
  const zoom = off.height / laidSize(other).height
  const [x, y] = [on.x - to.x - (off.x - from.x), on.y + on.height / 2 - to.y - (off.y + off.height / 2 - from.y)]
  const isSame = saysSame(part, other)
  const fill = part.matches('.f-glyph') && isSame ? getComputedStyle(other).backgroundColor : undefined
  return [
    play(part, ordered<Keyframe>(end, { transformOrigin: '0 50%', transform: `translate(${-x}px, ${-y}px) scale(${zoom})` }, { transformOrigin: '0 50%', transform: 'translate(0px, 0px) scale(1)' }), time, true),
    play(other, ordered<Keyframe>(end, { transformOrigin: '0 50%', transform: 'translate(0px, 0px) scale(1)' }, { transformOrigin: '0 50%', transform: `translate(${x / zoom}px, ${y / zoom}px) scale(${1 / zoom})` }), time, true),
    fade(part, (progress) => (isSame ? 1 : 1 - faceOpacity(progress)), time, end),
    fade(other, (progress) => (isSame ? 0 : faceOpacity(progress)), time, end),
    ...(fill ? [play(part, ordered<Keyframe>(end, { backgroundColor: fill }, { backgroundColor: getComputedStyle(part).backgroundColor }), time, true)] : []),
  ]
}

/** How round the face of the card and `sheet` are, from the start of the way to its end. */
export function radiiOf(sheet: Element, { copy, end }: CardSheet): [from: string, to: string] | undefined {
  const face = copy.part.querySelector('.f-card, .w-face')
  return face ? ordered(end, getComputedStyle(face).borderRadius, getComputedStyle(sheet).borderRadius) : undefined
}
