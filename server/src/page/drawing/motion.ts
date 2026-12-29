import { TIMES, type Timing } from './spring.ts'

/** The shake of a refused form, in milliseconds and in points at each of its turns. */
const SHAKE = 250
const TURNS = [0, 6, -4.8, 3, -1.5, 0]

/** The bar that a sheet leaves beside the one pushed over it, how far it is from that one, how much of its height goes at each end, and the padding of a sheet, in points, as in the app. */
const BAR = 8
const GAP = 8
const ENDS = 26
const PADDING = 13

/** The part of its width under which a sheet that turns into a bar shows nothing. */
const FADE_WIDTH = 0.3

/** The part of the way in which a card's face leaves, where what the sheet holds begins to come, also under a face that the card draws itself, and how soon that is clear. */
const CARD_SHARE = 0.5
const CONTENT_START = 0.2
const DRAWN_START = 0.3
const CONTENT_SOFTNESS = 4
const STEPS = 12

const SHEET = '.w-sheet'
const PARTS = `${SHEET}, ${SHEET} [data-key]:not(.w-busy), .w-card, .w-result`

/** How a person goes from one sheet to another: to a new one, back or forward to one they were on, or back with the one they leave dropped. */
export type Turn = 'push' | 'back' | 'forward' | 'pop'

type Box = { x: number; y: number; width: number; height: number }

/** A part in motion: its animations, the place it goes to, as a box and as the page lays it out, so a drawing that leaves that place alone lets it go on, and the face of a card that goes with it. */
type Run = { all: Animation[]; to: Box; laid: string; isLeaving: boolean; ghost?: HTMLElement }

/** A card that becomes a sheet, or that a sheet goes back into, with its place and a copy of its face, which goes from one corner of the sheet to the next. */
type Morph = { card: Element; ghost: HTMLElement; from: Box; way: { x: number; y: number }[]; isOpening: boolean }

/** A run that was stopped, and when each of its animations began. */
type Resting = Run & { began: { start: Animation['startTime']; time: Animation['currentTime'] }[] }

const isStill = () => matchMedia('(prefers-reduced-motion: reduce)').matches

const boxOf = (part: Element): Box => {
  const { left, top, width, height } = part.getBoundingClientRect()
  return { x: left, y: top, width, height }
}
/** Where the page lays a part out, which a slide of it does not change. */
const laidAt = (part: Element) => {
  const { offsetLeft, offsetTop, offsetWidth, offsetHeight } = part as HTMLElement
  return [offsetLeft, offsetTop, offsetWidth, offsetHeight].join(' ')
}

const isSame = (one: Box, other: Box) => (['x', 'y', 'width', 'height'] as const).every((side) => Math.abs(one[side] - other[side]) < 0.5)

const ease = (share: number) => {
  const at = Math.min(Math.max(share, 0), 1)
  return at * at * (3 - 2 * at)
}
const faceOpacity = (progress: number) => 1 - ease(progress / CARD_SHARE)
/** How much of what the sheet holds shows as it opens, as it closes, and both ways when the card draws a face of its own. */
const arriving = (progress: number) => 1 - (1 - ease((progress - CONTENT_START) / (1 - CONTENT_START))) ** (1 / CONTENT_SOFTNESS)
const leaving = (progress: number) => progress
const overDrawn = (progress: number) => Math.max((progress - DRAWN_START) / (1 - DRAWN_START), 0)
const faded = (opacity: (progress: number) => number): Keyframe[] => Array.from({ length: STEPS + 1 }, (_, at) => ({ opacity: opacity(at / STEPS) }))

/** The bar on the left or on the right of a sheet at `box`. */
const barAt = ({ x, y, width, height }: Box, isLeft: boolean): Box => ({ x: isLeft ? x - GAP - BAR : x + width + GAP, y: y + ENDS, width: BAR, height: Math.max(height - 2 * ENDS, BAR) })

/** Whether `one` says just what `other` says, with no word of it cut. */
const saysSame = (one: HTMLElement, other: HTMLElement) => one.innerHTML === other.innerHTML && other.scrollWidth <= other.clientWidth

/** A copy of what `card` shows, in its place over the page. */
function ghostOf(card: HTMLElement, { x, y, width }: Box): HTMLElement {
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

/** Plays `frames` on `part`, held at both ends until it is over, or until its owner stops it when `isOwned`: WebKit shows the first frame once more when the end is not held. */
function play(part: Element, frames: Keyframe[], time: Timing, isOwned = false): Animation {
  const animation = part.animate(frames, { ...time, fill: 'both' })
  if (!isOwned) animation.addEventListener('finish', () => animation.cancel())
  return animation
}

/** All that moves on a page. Each part goes from where it is seen to where it is drawn next, a group as one, at the times of the app. */
export class Motion {
  private readonly root: Element
  private readonly runs = new Map<Element, Run>()

  constructor(root: Element) {
    this.root = root
  }

  /** Makes `change` to the page, and moves what it put elsewhere; what a turning sheet holds only goes with it. */
  around(change: () => void): void {
    if (isStill()) {
      change()
      return
    }
    const before = new Map(this.parts().map((part) => [this.nameOf(part), { box: boxOf(part), group: part.className.split(' ')[0] }]))
    const sheet = this.root.querySelector(SHEET)?.getAttribute('data-key')
    const groups = new Set([...before.values()].map(({ group }) => group))
    change()
    const resting = this.rest()
    const isTurning = [...resting.values()].some(({ ghost }) => ghost?.matches('.w-leaving'))
    const parts = this.parts().filter((part) => !isTurning || part.matches(SHEET) || !part.closest(SHEET))
    const now = new Map(parts.map((part) => [part, boxOf(part)]))
    for (const part of parts) {
      const box = now.get(part) as Box
      const holder = part.parentElement?.closest(PARTS)
      const [old, oldHolder, nowHolder] = [before.get(this.nameOf(part))?.box, holder && before.get(this.nameOf(holder))?.box, holder && now.get(holder)]
      if (part.matches('.w-held') || this.runs.has(part)) continue
      const run = resting.get(part)
      const to = { ...box, x: box.x - (nowHolder?.x ?? 0), y: box.y - (nowHolder?.y ?? 0) }
      if (run && isSame(run.to, to)) this.resume(part, run)
      else run?.ghost?.remove()
      if (this.runs.has(part)) continue
      if (old && (!holder || oldHolder)) this.move(part, { ...old, x: old.x - (oldHolder?.x ?? 0), y: old.y - (oldHolder?.y ?? 0) }, to)
      else if (!old && (holder ? oldHolder && holder.closest(SHEET)?.getAttribute('data-key') === sheet : groups.has(part.className.split(' ')[0]))) play(part, [{ opacity: 0 }, { opacity: 1 }], TIMES['fade-in'])
    }
  }

  /** Makes `change`, which shows another sheet: the one before it shrinks to a bar on the side it goes to, and the new one grows out of a bar on the other. */
  turn(turn: Turn, change: () => void): void {
    const old = this.root.querySelector<HTMLElement>(SHEET)
    if (!old || isStill()) {
      change()
      return
    }
    this.halt()
    const from = boxOf(old)
    const edges = new Map(this.edges().map((edge) => [edge.dataset.key, boxOf(edge)]))
    const scrolls = [...old.children].map(({ scrollTop }) => scrollTop)
    const leaving = old.cloneNode(true) as HTMLElement
    change()
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    if (!sheet || sheet === old) return
    this.halt()
    const to = boxOf(sheet)
    const isLeft = turn === 'push' || turn === 'forward'
    const time = TIMES.grow
    leaving.classList.add('w-leaving')
    leaving.removeAttribute('data-key')
    leaving.inert = true
    leaving.ariaHidden = 'true'
    Object.assign(leaving.style, { left: `${from.x}px`, top: `${from.y}px`, width: `${from.width}px`, height: `${from.height}px` })
    document.body.append(leaving)
    for (const [at, child] of [...leaving.children].entries()) child.scrollTop = scrolls[at]
    const bar = barAt(to, isLeft)
    const end = turn === 'pop' ? { ...bar, x: bar.x + BAR / 2, width: 0 } : bar
    const moved = this.edges().map((edge) => {
      const was = edges.get(edge.dataset.key)
      const now = boxOf(edge)
      if (edge.dataset.key === `edge:${old.dataset.key?.replace('sheet:', '')}`) return play(edge, [{ opacity: 0 }, { opacity: 0 }], time, true)
      if (!was) return play(edge, [{ opacity: 0 }, { opacity: getComputedStyle(edge).opacity }], time, true)
      return play(edge, [{ transform: `translate(${was.x - now.x}px, ${was.y - now.y}px)`, height: `${was.height}px` }, { transform: 'none', height: `${now.height}px` }], time, true)
    })
    this.keep(sheet, [
      ...this.fitted(sheet, to, [barAt(from, !isLeft), to], time),
      ...this.fitted(leaving, from, [from, end], time),
      ...(turn === 'push' ? [play(sheet, [{ opacity: 0 }, { opacity: 1 }], time, true)] : []),
      ...(turn === 'pop' ? [play(leaving, [{ opacity: 1 }, { opacity: 0 }], time, true)] : []),
      ...moved,
    ], to, false, leaving)
  }

  /** Moves `sheet`, which lies at `own`, from one of `boxes` to the other. What it holds shrinks with its height, stays in its middle, and shows only where there is room for it. */
  private fitted(sheet: HTMLElement, own: Box, boxes: [Box, Box], time: Timing): Animation[] {
    const paddings = boxes.map(({ width, height }) => ({ x: Math.min(PADDING, width / 2), y: Math.min(PADDING, height / 2) }))
    const frames = boxes.map((box, at) => ({ transform: `translate(${box.x - own.x}px, ${box.y - own.y}px)`, width: `${box.width}px`, height: `${box.height}px`, padding: `${paddings[at].y}px ${paddings[at].x}px`, marginRight: `${own.width - box.width}px` }))
    const shares = boxes.map(({ width }) => width / own.width)
    const shown = faded((progress) => Math.min(Math.max((shares[0] + (shares[1] - shares[0]) * progress - FADE_WIDTH) / (1 - FADE_WIDTH), 0), 1))
    const inside = [...sheet.children].flatMap((child) => {
      const { offsetWidth, offsetHeight } = child as HTMLElement
      const box = boxOf(child)
      const [left, top] = [box.x - own.x, box.y - own.y]
      const steps = boxes.map(({ width, height }, at) => {
        const scale = Math.min(height / own.height, 1)
        const [x, y] = [scale * (left - own.width / 2) + width / 2 - (left - PADDING + paddings[at].x), scale * top - (top - PADDING + paddings[at].y)]
        return { transformOrigin: '0 0', transform: `translate(${x}px, ${y}px) scale(${scale})`, width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }
      })
      return [play(child, steps, time, true), play(child, shown, time, true)]
    })
    return [play(sheet, frames, time, true), ...inside]
  }

  /** The bars beside the sheet. */
  private edges(): HTMLElement[] {
    return [...this.root.querySelectorAll<HTMLElement>('.w-edge')]
  }

  /** Shakes a form whose save was refused. */
  shake(): void {
    if (!isStill()) this.root.querySelector('.w-form')?.animate(TURNS.map((x) => ({ transform: `translateX(${x}px)` })), { duration: SHAKE })
  }

  /** Grows the sheet out of `card`: its glass takes the size and the corner of the sheet, while the face of the card gives way to the sheet's words. */
  grow(card: Element | null): void {
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    if (!sheet || isStill()) return
    if (!card) {
      play(sheet, [{ opacity: 0 }, { opacity: 1 }], TIMES['fade-in'])
      return
    }
    this.halt()
    const [from, to] = [boxOf(card), boxOf(sheet)]
    this.start(sheet, [this.frame(sheet, from, to, card), this.frame(sheet, to, to)], TIMES.grow, to, { card, ghost: ghostOf(card as HTMLElement, from), from, way: [{ x: 0, y: 0 }, { x: to.x - from.x, y: to.y - from.y }], isOpening: true })
  }

  /** Shrinks the sheet back into `card`, or fades it when there is none; done when the time of that is over. */
  async shrink(card: Element | null): Promise<void> {
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    if (!sheet || isStill()) return
    const time = card ? TIMES.shrink : TIMES['fade-out']
    const seen = boxOf(sheet)
    this.halt()
    for (const edge of this.edges()) play(edge, [{ opacity: getComputedStyle(edge).opacity }, { opacity: 0 }], TIMES['fade-out'], true)
    const natural = boxOf(sheet)
    if (card) {
      const to = boxOf(card)
      this.start(sheet, [this.frame(sheet, seen, natural), this.frame(sheet, to, natural, card)], time, natural, { card, ghost: ghostOf(card as HTMLElement, to), from: to, way: [{ x: seen.x - to.x, y: seen.y - to.y }, { x: 0, y: 0 }], isOpening: false })
    } else this.runs.set(sheet, { all: [play(sheet, [{ opacity: 1 }, { opacity: 0 }], time, true)], to: natural, laid: '', isLeaving: true })
    await new Promise((resolve) => setTimeout(resolve, time.duration))
  }

  private move(part: Element, from: Box, to: Box): void {
    const isSheet = part.matches(SHEET)
    const isPut = Math.abs(from.x - to.x) + Math.abs(from.y - to.y) < 1
    if (isPut && (!isSheet || isSame(from, to))) return
    if (isSheet) {
      this.start(part as HTMLElement, [this.frame(part, from, to), this.frame(part, to, to)], TIMES.move, to)
      return
    }
    const scale = to.width / ((part as HTMLElement).offsetWidth || to.width) || 1
    this.keep(part, [play(part, [{ transform: `translate(${(from.x - to.x) / scale}px, ${(from.y - to.y) / scale}px)` }, { transform: 'none' }], TIMES.move, true)], to)
  }

  /** The sheet `part` as it looks at `box` when it lies at `to`, in a margin that keeps its room as wide, so the page does not centre it anew, and with the corner of `card` when it has that one's shape. */
  private frame(part: Element, box: Box, to: Box, card?: Element): Keyframe {
    const shape = card?.querySelector<HTMLElement>('.f-card')
    const radius = shape ? parseFloat(getComputedStyle(shape).borderRadius) * (box.width / shape.offsetWidth) : parseFloat(getComputedStyle(part).borderRadius)
    return { transform: `translate(${box.x - to.x}px, ${box.y - to.y}px)`, width: `${box.width}px`, height: `${box.height}px`, marginRight: `${to.width - box.width}px`, borderRadius: `${radius}px` }
  }

  /** Moves a sheet by `frames`. What it holds keeps its own size, so it is laid out once and only the edge of the glass passes over it. */
  private start(sheet: HTMLElement, frames: Keyframe[], time: Timing, to: Box, morph?: Morph): void {
    const crossed = morph ? this.cross(sheet, time, to, morph) : []
    const inside = [...sheet.children].map((child) => {
      const { offsetWidth, offsetHeight } = child as HTMLElement
      const size = { width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }
      return play(child, [size, size], time, true)
    })
    this.keep(sheet, [play(sheet, frames, time, true), ...inside, ...crossed], to, morph?.isOpening === false, morph?.ghost)
  }

  /** Turns the face of a card into the sheet, or back. The icon and the words of a card with no drawing of its own travel to those of the sheet as one header; the rest fades, and a button shows once the glass reaches it and the face of the card has gone. */
  private cross(sheet: HTMLElement, time: Timing, to: Box, { card, ghost, from, way, isOpening }: Morph): Animation[] {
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
    const carried = pairs.flatMap(([part, other]) => (other ? this.carry(part, other, time, to, from, isOpening) : [fade(part, content)]))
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
  private carry(part: HTMLElement, other: HTMLElement, time: Timing, to: Box, from: Box, isOpening: boolean): Animation[] {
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

  private keep(part: Element, all: Animation[], to: Box, isLeaving = false, ghost?: HTMLElement): void {
    this.runs.set(part, { all, to, laid: laidAt(part), isLeaving, ghost })
    all[0].addEventListener('finish', () => {
      if (isLeaving || this.runs.get(part)?.all !== all) return
      this.runs.delete(part)
      for (const each of all) each.cancel()
      ghost?.remove()
    })
  }

  /** Stops each motion whose place is new, and that of a sheet, whose size it changes, so they can be measured where they are drawn; gives those of the sheet that may go on. */
  private rest(): Map<Element, Resting> {
    const resting = new Map<Element, Resting>()
    for (const [part, run] of this.runs) {
      if (part.isConnected && (run.isLeaving || (!part.matches(SHEET) && !part.matches('.w-held') && run.laid === laidAt(part)))) continue
      if (part.isConnected && part.matches(SHEET)) resting.set(part, { ...run, began: run.all.map(({ startTime, currentTime }) => ({ start: startTime, time: currentTime })) })
      for (const each of run.all) each.cancel()
      if (!resting.has(part)) run.ghost?.remove()
      this.runs.delete(part)
    }
    return resting
  }

  /** Stops what `rest` stops, for good. */
  private halt(): void {
    for (const { ghost } of this.rest().values()) ghost?.remove()
  }

  private resume(part: Element, { began, ...run }: Resting): void {
    for (const [at, each] of run.all.entries()) {
      const { start, time } = began[at]
      each.play()
      if (start === null) each.currentTime = time
      else each.startTime = start
    }
    this.runs.set(part, run)
  }

  private parts(): Element[] {
    return [...this.root.querySelectorAll(PARTS)]
  }

  /** A sheet keeps its name when another takes its place, since it is the same glass; what it holds does not. */
  private nameOf(part: Element): string {
    const sheet = part.closest(SHEET)
    return part === sheet ? SHEET : `${sheet?.getAttribute('data-key') ?? ''}/${part.getAttribute('data-key')}`
  }
}
