/** The times and the curve of the app's own motion, in milliseconds. */
const MOVE = 250
const GROW = 250
const SHRINK = 150
const FADE = 100
const SHAKE = 250
const CURVE = 'cubic-bezier(0.2, 0.1, 0.2, 1)'
const REACH = 6
const PUSH = 24

const isStill = () => matchMedia('(prefers-reduced-motion: reduce)').matches

/** Where each part of a page stands, to move it from there to where it stands next. */
export class Places {
  private readonly at: Map<string, DOMRect>
  private readonly root: Element

  constructor(root: Element) {
    this.root = root
    this.at = new Map(isStill() ? [] : this.parts().map((part) => [this.nameOf(part), part.getBoundingClientRect()]))
  }

  /** Moves each part from its old place, a group as one, and fades in each new one of a sheet that was there before. */
  settle(): void {
    if (!this.at.size) return
    const moved = new Map<Element, { x: number; y: number }>()
    for (const part of this.parts()) {
      const old = this.at.get(this.nameOf(part))
      const holder = part.parentElement?.closest('[data-key]')
      if (!old) {
        if (holder && this.at.has(this.nameOf(holder))) part.animate([{ opacity: 0 }, { opacity: 1 }], { duration: FADE })
        continue
      }
      const next = part.getBoundingClientRect()
      const by = { x: old.left - next.left, y: old.top - next.top }
      moved.set(part, by)
      const carried = (holder && moved.get(holder)) || { x: 0, y: 0 }
      const own = { x: by.x - carried.x, y: by.y - carried.y }
      if (Math.abs(own.x) + Math.abs(own.y) < 1) continue
      part.animate([{ transform: `translate(${own.x}px, ${own.y}px)` }, { transform: 'none' }], { duration: MOVE, easing: CURVE })
    }
  }

  private parts(): Element[] {
    return [...this.root.querySelectorAll('.w-sheet [data-key]')]
  }

  private nameOf(part: Element): string {
    return `${part.closest('.w-sheet')?.getAttribute('data-key')}/${part.getAttribute('data-key')}`
  }
}

/** Slides a new sheet in: from the right when it is pushed, from the left when the one over it left. */
export function slide(sheet: Element | null, isBack: boolean): void {
  if (sheet && !isStill()) sheet.animate([{ opacity: 0, transform: `translateX(${isBack ? -PUSH : PUSH}px)` }, { opacity: 1, transform: 'none' }], { duration: MOVE, easing: CURVE })
}

/** Shakes a form whose save was refused. */
export function shake(part: Element | null): void {
  if (part && !isStill()) part.animate([0, -REACH, REACH, -REACH / 2, REACH / 2, 0].map((x) => ({ transform: `translateX(${x}px)` })), { duration: SHAKE })
}

/** Grows a sheet out of its card, or shrinks it back into it; done once it is there. */
export async function grow(sheet: Element | null, card: Element | null, isBack = false): Promise<void> {
  if (!sheet || !card || isStill()) return
  const [from, to] = [card, sheet].map((each) => each.getBoundingClientRect())
  const small = { opacity: 0, transformOrigin: '0 0', transform: `translate(${from.left - to.left}px, ${from.top - to.top}px) scale(${from.width / to.width}, ${from.height / Math.max(to.height, 1)})` }
  const whole = { opacity: 1, transformOrigin: '0 0', transform: 'none' }
  await sheet.animate(isBack ? [whole, small] : [small, whole], { duration: isBack ? SHRINK : GROW, easing: CURVE, fill: isBack ? 'forwards' : 'none' }).finished.catch(() => undefined)
}

/** Opens a sheet that waited, from its `height` with nothing on it to the one it has now. */
export function unfold(sheet: HTMLElement, height: number): void {
  if (!isStill() && sheet.offsetHeight !== height) sheet.animate([{ height: `${height}px`, overflow: 'hidden' }, { height: `${sheet.offsetHeight}px`, overflow: 'hidden' }], { duration: MOVE, easing: CURVE })
}
