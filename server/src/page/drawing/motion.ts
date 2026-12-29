import { TIMES, type Timing } from './spring.ts'

/** The shake of a refused form, in milliseconds and in points at each of its turns. */
const SHAKE = 250
const TURNS = [0, 6, -4.8, 3, -1.5, 0]

/** How far a sheet comes from at the side when it is pushed, in points. */
const PUSH = 24

/** The part of the way in which a card's face leaves, the point at which the sheet's own words begin, and how soon they are clear. */
const CARD_SHARE = 0.5
const CONTENT_START = 0.2
const CONTENT_SOFTNESS = 4
const STEPS = 12

const SHEET = '.w-sheet'
const PARTS = `${SHEET}, ${SHEET} [data-key]:not(.w-busy), .w-card, .w-result`

type Box = { x: number; y: number; width: number; height: number }

/** A part in motion: its animations, and the place it goes to, as a box and as the page lays it out, so a drawing that leaves that place alone lets it go on. */
type Run = { all: Animation[]; to: Box; laid: string; isLeaving: boolean }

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
const wordsOpacity = (progress: number) => 1 - (1 - ease((progress - CONTENT_START) / (1 - CONTENT_START))) ** (1 / CONTENT_SOFTNESS)
const faded = (opacity: (progress: number) => number): Keyframe[] => Array.from({ length: STEPS + 1 }, (_, at) => ({ opacity: opacity(at / STEPS) }))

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

  /** Makes `change` to the page, and moves what it put elsewhere. */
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
    const parts = this.parts()
    const now = new Map(parts.map((part) => [part, boxOf(part)]))
    for (const part of parts) {
      const box = now.get(part) as Box
      const holder = part.parentElement?.closest(PARTS)
      const [old, oldHolder, nowHolder] = [before.get(this.nameOf(part))?.box, holder && before.get(this.nameOf(holder))?.box, holder && now.get(holder)]
      if (part.matches('.w-held') || this.runs.has(part)) continue
      const run = resting.get(part)
      const to = { ...box, x: box.x - (nowHolder?.x ?? 0), y: box.y - (nowHolder?.y ?? 0) }
      if (run && isSame(run.to, to)) this.resume(part, run)
      else if (old && (!holder || oldHolder)) this.move(part, { ...old, x: old.x - (oldHolder?.x ?? 0), y: old.y - (oldHolder?.y ?? 0) }, to)
      else if (!old && (holder ? oldHolder && holder.closest(SHEET)?.getAttribute('data-key') === sheet : groups.has(part.className.split(' ')[0]))) play(part, [{ opacity: 0 }, { opacity: 1 }], TIMES['fade-in'])
    }
  }

  /** Slides the inside of a new sheet in: from the right when it is pushed, from the left when the one over it left. */
  slide(isBack: boolean): void {
    if (isStill()) return
    for (const part of this.root.querySelector(SHEET)?.children ?? []) play(part, [{ opacity: 0, transform: `translateX(${isBack ? -PUSH : PUSH}px)` }, { opacity: 1, transform: 'none' }], TIMES.move)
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
    this.rest()
    const [from, to] = [boxOf(card), boxOf(sheet)]
    this.start(sheet, [this.frame(sheet, from, to, card), this.frame(sheet, to, to)], TIMES.grow, to, faded(wordsOpacity))
    this.face(card, from, [{ x: 0, y: 0 }, { x: to.x - from.x, y: to.y - from.y }], TIMES.grow, faded(faceOpacity))
  }

  /** Shrinks the sheet back into `card`, or fades it when there is none; done when the time of that is over. */
  async shrink(card: Element | null): Promise<void> {
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    if (!sheet || isStill()) return
    const time = card ? TIMES.shrink : TIMES['fade-out']
    const seen = boxOf(sheet)
    this.rest()
    const natural = boxOf(sheet)
    if (card) {
      const to = boxOf(card)
      this.start(sheet, [this.frame(sheet, seen, natural), this.frame(sheet, to, natural, card)], time, natural, [{ opacity: 1 }, { opacity: 0 }], true)
      this.face(card, to, [{ x: seen.x - to.x, y: seen.y - to.y }, { x: 0, y: 0 }], time, faded((progress) => faceOpacity(1 - progress)))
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

  /** The sheet `part` as it looks at `box` when it lies at `to`, with the corner of `card` when it has that one's shape. */
  private frame(part: Element, box: Box, to: Box, card?: Element): Keyframe {
    const shape = card?.querySelector<HTMLElement>('.f-card')
    const radius = shape ? parseFloat(getComputedStyle(shape).borderRadius) * (box.width / shape.offsetWidth) : parseFloat(getComputedStyle(part).borderRadius)
    return { transform: `translate(${box.x - to.x}px, ${box.y - to.y}px)`, width: `${box.width}px`, height: `${box.height}px`, borderRadius: `${radius}px` }
  }

  /** Moves a sheet by `frames`. What it holds keeps its own size, so it is laid out once and only the edge of the glass passes over it. */
  private start(sheet: HTMLElement, frames: Keyframe[], time: Timing, to: Box, words?: Keyframe[], isLeaving = false): void {
    const inside = [...sheet.children].flatMap((child) => {
      const { offsetWidth, offsetHeight } = child as HTMLElement
      const size = { width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }
      return [play(child, [size, size], time, true), ...(words && !child.matches('.w-head') ? [play(child, words, time, true)] : [])]
    })
    this.keep(sheet, [play(sheet, frames, time, true), ...inside], to, isLeaving)
  }

  /** Shows the face of `card` over the sheet while one becomes the other. */
  private face(card: Element, at: Box, way: { x: number; y: number }[], time: Timing, opacity: Keyframe[]): void {
    const face = card.querySelector<HTMLElement>('.f-card')?.cloneNode(true) as HTMLElement | undefined
    if (!face) return
    const layer = document.createElement('div')
    layer.className = 'w-ghost'
    layer.inert = true
    const scale = at.width / ((card as HTMLElement).offsetWidth || at.width)
    layer.style.cssText = `left:${at.x}px;top:${at.y}px;width:${at.width / scale}px;scale:${scale}`
    layer.append(face)
    document.body.append(layer)
    play(layer, way.map(({ x, y }) => ({ translate: `${x}px ${y}px` })), time, true)
    play(face, opacity, time, true)
    setTimeout(() => layer.remove(), time.duration)
  }

  private keep(part: Element, all: Animation[], to: Box, isLeaving = false): void {
    const run = { all, to, laid: laidAt(part), isLeaving }
    this.runs.set(part, run)
    all[0].addEventListener('finish', () => {
      if (isLeaving || this.runs.get(part) !== run) return
      this.runs.delete(part)
      for (const each of all) each.cancel()
    })
  }

  /** Stops each motion whose place is new, and that of a sheet, whose size it changes, so they can be measured where they are drawn; gives those of the sheet that may go on. */
  private rest(): Map<Element, Resting> {
    const resting = new Map<Element, Resting>()
    for (const [part, run] of this.runs) {
      if (part.isConnected && (run.isLeaving || (!part.matches(SHEET) && !part.matches('.w-held') && run.laid === laidAt(part)))) continue
      if (part.isConnected && part.matches(SHEET)) resting.set(part, { ...run, began: run.all.map(({ startTime, currentTime }) => ({ start: startTime, time: currentTime })) })
      for (const each of run.all) each.cancel()
      this.runs.delete(part)
    }
    return resting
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
