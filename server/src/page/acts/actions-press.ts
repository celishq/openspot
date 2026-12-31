import type { Point } from './menu-place.ts'

/** How long a finger rests on a part before its actions show, in milliseconds, and how far it may move meanwhile, in points. */
const REST = 450
const SLACK = 10

/** The press that asks for the actions of a part, as in the app: a right click, or a finger that rests on it. */
export class ActionsPress {
  private readonly root: HTMLElement
  private readonly show: (target: Element, at: Point) => boolean
  private resting?: { timer: ReturnType<typeof setTimeout>; at: Point }
  private hasShown = false

  /** `show` shows the actions of a part at a point; whether it has some. */
  constructor(root: HTMLElement, show: (target: Element, at: Point) => boolean) {
    this.root = root
    this.show = show
  }

  listen(): void {
    this.root.addEventListener('contextmenu', (event) => {
      if (this.hasShown || this.show(event.target as Element, event)) event.preventDefault()
    })
    this.root.addEventListener('pointerdown', (event) => this.press(event))
    addEventListener('pointermove', ({ x, y }) => this.resting && Math.hypot(x - this.resting.at.x, y - this.resting.at.y) > SLACK && this.release())
    addEventListener('pointerup', () => this.release())
    addEventListener('pointercancel', () => this.release())
    this.root.addEventListener('click', (event) => {
      if (!this.hasShown) return
      this.hasShown = false
      event.stopPropagation()
      event.preventDefault()
    }, true)
  }

  private press({ pointerType, target, x, y }: PointerEvent): void {
    this.release()
    this.hasShown = false
    if (pointerType !== 'touch') return
    const at = { x, y }
    this.resting = { at, timer: setTimeout(() => { this.hasShown = this.show(target as Element, at) }, REST) }
  }

  private release(): void {
    clearTimeout(this.resting?.timer)
    this.resting = undefined
  }
}
