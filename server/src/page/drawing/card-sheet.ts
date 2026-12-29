import { type Box, boxOf, faded, play } from './play.ts'
import type { Timing } from './spring.ts'

/** The part of the way in which a card's face leaves, where what the sheet holds begins to come, also under a face that the card draws itself, and how soon that is clear. */
const CARD_SHARE = 0.5
const CONTENT_START = 0.2
const DRAWN_START = 0.3
const CONTENT_SOFTNESS = 4

/** A card that becomes a sheet, or that a sheet goes back into, with its place and a copy of its face, which goes from one corner of the sheet to the next. */
export type CardSheet = { card: Element; ghost: HTMLElement; from: Box; way: { x: number; y: number }[]; isOpening: boolean }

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
export function ghostOf(card: HTMLElement, { x, y, width }: Box): HTMLElement {
  const ghost = card.cloneNode(true) as HTMLElement
  ghost.classList.remove('w-out', 'w-chosen')
  ghost.classList.add('w-ghost')
  for (const name of ['data-key', 'data-card', 'data-found', 'role']) ghost.removeAttribute(name)
  ghost.inert = true
  const own = card.offsetWidth || width
  Object.assign(ghost.style, { left: `${x}px`, top: `${y}px`, width: `${own}px`, scale: `${width / own}` })
  document.body.append(ghost)
  return ghost
}

/** The sheet `part` as it looks at `box` when it lies at `to`, in a margin that keeps its room as wide, so the page does not centre it anew, and with the corner of `card` when it has that one's shape. */
export function glassAt(part: Element, box: Box, to: Box, card?: Element): Keyframe {
  const shape = card?.querySelector<HTMLElement>('.f-card')
  const radius = shape ? parseFloat(getComputedStyle(shape).borderRadius) * (box.width / shape.offsetWidth) : parseFloat(getComputedStyle(part).borderRadius)
  return { transform: `translate(${box.x - to.x}px, ${box.y - to.y}px)`, width: `${box.width}px`, height: `${box.height}px`, marginRight: `${to.width - box.width}px`, borderRadius: `${radius}px` }
}

/** Moves the glass of a sheet by `frames`. What it holds keeps its own size, so it is laid out once and only the edge of the glass passes over it. */
export function moveGlass(sheet: HTMLElement, frames: Keyframe[], time: Timing): Animation[] {
  const inside = [...sheet.children].map((child) => {
    const { offsetWidth, offsetHeight } = child as HTMLElement
    const size = { width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }
    return play(child, [size, size], time, true)
  })
  return [play(sheet, frames, time, true), ...inside]
}

/** Turns the face of a card into the sheet, or back. The icon and the words of a card with no drawing of its own travel to those of the sheet as one header; the rest fades, and a button shows once the glass reaches it and the face of the card has gone. */
export function cross(sheet: HTMLElement, time: Timing, to: Box, { card, ghost, from, way, isOpening }: CardSheet): Animation[] {
  const fade = (part: Element, opacity: (progress: number) => number) => play(part, faded((share) => opacity(isOpening ? share : 1 - share)), time, true)
  const reached = (part: Element) => {
    const { x, width } = boxOf(part)
    return (progress: number) => Math.min(1 - faceOpacity(progress), Math.max((from.width + (to.width - from.width) * progress - (x - to.x + width / 2)) / (width / 2), 0))
  }
  const isHeader = ghost.querySelector('.f-undrawn') !== null
  const content = isHeader ? (isOpening ? arriving : leaving) : overDrawn
  const [head, ...rest] = sheet.children
  const [lead, words, ...others] = head.children
  const own = [lead, ...words.children] as HTMLElement[]
  const its = isHeader ? ['.f-glyph', '.f-title', '.f-detail'].map((at) => ghost.querySelector<HTMLElement>(at)) : []
  const pairs = own.map((part, at) => [part, its[at]] as const)
  const left = isHeader ? [...ghost.querySelectorAll('.f-glyph, .f-title, .f-detail, .f-tone-dot, .f-undrawn > :not(.f-glyph, .w-glyph, .f-words), .w-more')].filter((part) => !pairs.some(([, other]) => other === part)) : [...ghost.children]
  const accent = getComputedStyle(sheet).getPropertyValue('--f-accent')
  const isRinged = card.matches('.w-chosen') && matchMedia('(hover: hover)').matches
  const ring = [{ outlineColor: accent }, { outlineColor: 'transparent', offset: CARD_SHARE }, { outlineColor: 'transparent' }]
  const carried = pairs.flatMap(([part, other]) => (other ? carry(part, other, time, to, from, isOpening) : [fade(part, content)]))
  return [
    ...carried,
    play(ghost, way.map(({ x, y }) => ({ translate: `${x}px ${y}px` })), time, true),
    ...left.map((part) => fade(part, faceOpacity)),
    ...others.map((part) => fade(part, part.matches('button') ? reached(part) : content)),
    ...rest.map((part) => fade(part, content)),
    ...(isRinged ? [play(sheet, isOpening ? ring : [{ outlineColor: 'transparent' }, { outlineColor: 'transparent', offset: 1 - CARD_SHARE }, { outlineColor: accent }], time, true)] : []),
  ]
}

/** Moves `part` of the sheet and the card's `other` between their two places as one. What both say stays, and what differs gives way to the other. */
function carry(part: HTMLElement, other: HTMLElement, time: Timing, to: Box, from: Box, isOpening: boolean): Animation[] {
  const [on, off] = [boxOf(part), boxOf(other)]
  const zoom = off.height / other.offsetHeight
  const [x, y] = [on.x - to.x - (off.x - from.x), on.y + on.height / 2 - to.y - (off.y + off.height / 2 - from.y)]
  const isSame = saysSame(part, other)
  const fill = part.matches('.f-glyph') && isSame ? getComputedStyle(other).backgroundColor : undefined
  const ordered = (atCard: Keyframe, atSheet: Keyframe) => (isOpening ? [atCard, atSheet] : [atSheet, atCard])
  const shown = (opacity: (progress: number) => number) => faded((share) => opacity(isOpening ? share : 1 - share))
  return [
    play(part, ordered({ transformOrigin: '0 50%', transform: `translate(${-x}px, ${-y}px) scale(${zoom})` }, { transformOrigin: '0 50%', transform: 'translate(0px, 0px) scale(1)' }), time, true),
    play(other, ordered({ transformOrigin: '0 50%', transform: 'translate(0px, 0px) scale(1)' }, { transformOrigin: '0 50%', transform: `translate(${x / zoom}px, ${y / zoom}px) scale(${1 / zoom})` }), time, true),
    play(part, shown((progress) => (isSame ? 1 : 1 - faceOpacity(progress))), time, true),
    play(other, shown((progress) => (isSame ? 0 : faceOpacity(progress))), time, true),
    ...(fill ? [play(part, ordered({ backgroundColor: fill }, { backgroundColor: getComputedStyle(part).backgroundColor }), time, true)] : []),
  ]
}
