import { type SheetMorph, copyOf, cross, radiusOf } from './sheet-morph.ts'
import { Glass } from './glass.ts'
import { type Box, between, boxOf, fade, isStill, once, play } from './play.ts'
import { Runs } from './runs.ts'
import { barsOf, type SheetStep, stepSheet } from './sheet-step.ts'
import { TIMES, type Timing } from './spring.ts'

/** The shake of a refused form, in milliseconds and in points at each of its turns. */
const SHAKE = 250
const TURNS = [0, 6, -4.8, 3, -1.5, 0]

const SHEET = '.w-sheet'
const PARTS = '.w-card, .w-landing, .w-result'

/** The size that the page gives a card, which it may still be on its way to. */
const sizeOf = (card: HTMLElement | null) => (card ? `${card.style.width} ${card.style.height}` : '')

/** Lets what a card showed in its last size, `old`, give way to what it shows now, while the card itself goes to its new size. */
function reface(card: HTMLElement, old: HTMLElement): void {
  for (const part of card.querySelectorAll('.f-card > *')) once(fade(part, between(0, 1), TIMES['fade-in']))
  old.classList.add('w-was')
  card.querySelector('.w-face')?.append(old)
  fade(old, between(1, 0), TIMES['fade-out']).addEventListener('finish', () => old.remove())
}

/** All that moves on a page. Each part goes from where it is seen to where it is drawn next, a group as one, at the times of the app. */
export class Motion {
  private readonly root: Element
  private readonly runs = new Runs()
  private isCut = false

  constructor(root: Element) {
    this.root = root
  }

  /** Makes `change` to the page, and moves what it put elsewhere on the board; an open sheet takes its new size and what it holds at once. */
  around(change: () => void): void {
    if (this.isCut || isStill()) {
      change()
      this.runs.clear()
      return
    }
    const before = new Map(this.parts().map((part) => [this.nameOf(part), { box: boxOf(part), group: part.className.split(' ')[0] }]))
    const pulled = this.root.querySelector<HTMLElement>('.w-pulled')
    const [size, face] = [sizeOf(pulled), pulled?.querySelector('.f-card')?.cloneNode(true) as HTMLElement | undefined]
    const groups = new Set([...before.values()].map(({ group }) => group))
    change()
    if (pulled && face && pulled.matches('.w-pulled') && sizeOf(pulled) !== size) reface(pulled, face)
    this.runs.clear()
    for (const [part, to] of this.parts().map((each) => [each, boxOf(each)] as const)) {
      const old = before.get(this.nameOf(part))?.box
      if (part.matches('.w-held:not(.w-pulled)') || this.runs.has(part)) continue
      if (old) this.move(part, old, to)
      else if (groups.has(part.className.split(' ')[0])) once(fade(part, between(0, 1), TIMES['fade-in']))
    }
  }

  /** Makes `change` at once, and moves nothing that it put elsewhere. */
  cut(change: () => void): void {
    this.isCut = true
    try {
      change()
    } finally {
      this.isCut = false
    }
  }

  /** Makes `change`, which shows another sheet, and steps to it. */
  step(step: SheetStep, change: () => void): void {
    if (isStill()) change()
    else stepSheet(this.root, this.runs, step, change)
  }

  /** The sheet that is on its way to its place, which shows nothing new until it is there. */
  get coming(): HTMLElement | undefined {
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    return sheet && this.runs.comes(sheet) ? sheet : undefined
  }

  /** Waits until the sheet that comes is there. */
  async rests(): Promise<void> {
    if (this.coming) await this.runs.over(this.coming)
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
      once(fade(sheet, between(0, 1), TIMES['fade-in']))
      return
    }
    this.runs.halt()
    const [from, to] = [boxOf(card), boxOf(sheet)]
    this.start(sheet, [from, to], TIMES.grow, to, { card, copy: copyOf(card as HTMLElement, from), from, way: [{ x: 0, y: 0 }, { x: to.x - from.x, y: to.y - from.y }], end: 'shown' })
  }

  /** Brings a sheet that goes back into its card out again, from where it is; whether one was on its way. */
  regrow(): boolean {
    const sheet = this.root.querySelector(SHEET)
    return sheet !== null && this.runs.turn(sheet, 'shown')
  }

  /** Shrinks the sheet back into `card`, from where it is, or fades it when there is none; whether it got there, and was not brought out again. */
  async shrink(card: Element | null): Promise<boolean> {
    const sheet = this.root.querySelector<HTMLElement>(SHEET)
    if (!sheet || isStill()) return true
    if (this.runs.turn(sheet, 'gone')) return this.runs.left(sheet)
    const time = card ? TIMES.shrink : TIMES['fade-out']
    const from = new Glass(sheet).box
    this.runs.halt()
    for (const edge of barsOf(this.root)) fade(edge, between(Number(getComputedStyle(edge).opacity), 0), TIMES['fade-out'])
    const natural = boxOf(sheet)
    if (card) {
      const to = boxOf(card)
      this.start(sheet, [from, to], time, natural, { card, copy: copyOf(card as HTMLElement, to), from: to, way: [{ x: from.x - to.x, y: from.y - to.y }, { x: 0, y: 0 }], end: 'gone' })
    } else this.runs.keep(sheet, [fade(sheet, between(1, 0), time)], 'gone')
    return this.runs.left(sheet)
  }

  private move(part: Element, from: Box, to: Box): void {
    if (Math.abs(from.x - to.x) + Math.abs(from.y - to.y) < 1) return
    const scale = to.width / ((part as HTMLElement).offsetWidth || to.width) || 1
    this.runs.keep(part, [play(part, [{ transform: `translate(${(from.x - to.x) / scale}px, ${(from.y - to.y) / scale}px)` }, { transform: 'none' }], TIMES.move)])
  }

  /** Moves a sheet between `boxes`, out of a card or back into it when it `crosses` one. */
  private start(sheet: HTMLElement, boxes: [Box, Box], time: Timing, own: Box, crosses?: SheetMorph): void {
    const crossed = crosses ? cross(sheet, time, own, crosses) : []
    const radius = crosses && radiusOf(sheet, crosses)
    this.runs.keep(sheet, [...new Glass(sheet).move({ boxes, own, radius }, time), ...crossed], crosses?.end, crosses?.copy)
  }

  private parts(): Element[] {
    return [...this.root.querySelectorAll(PARTS)]
  }

  private nameOf(part: Element): string {
    return part.getAttribute('data-key') ?? ''
  }
}
