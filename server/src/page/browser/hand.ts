import type { LiveBoard } from './live-board.ts'

/** How far a pointer goes before it moves a card, in points, and how long a finger rests on a card before it takes it, in milliseconds. */
const SLACK = 4
const REST = 200

/** The hand of a person on the board: a pointer that takes a card or its corner, moves it and lets it go. */
export class Hand {
  private readonly root: HTMLElement
  private readonly board: LiveBoard
  private readonly draw: () => void
  private down?: { id: string; pointer: number; x: number; y: number; isResize: boolean; resting?: ReturnType<typeof setTimeout> }
  private hasMoved = false

  constructor(root: HTMLElement, board: LiveBoard, draw: () => void) {
    this.root = root
    this.board = board
    this.draw = draw
  }

  listen(): void {
    this.root.addEventListener('pointerdown', (event) => this.press(event))
    addEventListener('pointermove', (event) => this.move(event))
    addEventListener('pointerup', () => this.release())
    addEventListener('pointercancel', () => this.release(true))
    this.root.addEventListener('touchmove', (event) => this.board.isHolding && event.preventDefault(), { passive: false })
    this.root.addEventListener('click', (event) => {
      if (!this.hasMoved && !(this.board.isArranging && (event.target as Element).closest('.w-face'))) return
      this.hasMoved = false
      event.stopPropagation()
      event.preventDefault()
    }, true)
  }

  /** Puts the held card back where it was; whether there was one. */
  cancel(): boolean {
    const { isHolding } = this.board
    if (isHolding) this.release(true)
    return isHolding
  }

  private press(event: PointerEvent): void {
    this.hasMoved = false
    const target = event.target as Element
    const card = target.closest<HTMLElement>('[data-card]')
    if (!card || event.button !== 0 || this.down || !this.board.isArranging || target.closest('.w-off')) return
    const isResize = target.closest('[data-grip]') !== null
    const down = { id: card.dataset.card ?? '', pointer: event.pointerId, x: event.clientX, y: event.clientY, isResize }
    if (event.pointerType !== 'touch' || isResize) event.preventDefault()
    this.down = { ...down, resting: event.pointerType === 'touch' && !isResize ? setTimeout(() => this.take(), REST) : undefined }
  }

  private take(): void {
    if (!this.down) return
    this.down.resting = undefined
    this.hasMoved = true
    this.board.take(this.down.id, this.down.isResize)
  }

  private move(event: PointerEvent): void {
    const { down, board } = this
    if (!down || event.pointerId !== down.pointer) return
    const [x, y] = [event.clientX - down.x, event.clientY - down.y]
    if (!board.isHolding) {
      if (Math.hypot(x, y) < SLACK) return
      if (down.resting !== undefined) {
        this.release(true)
        return
      }
      this.take()
    }
    if (board.drag(x, y)) this.draw()
    else this.root.querySelector<HTMLElement>('.w-held')?.style.setProperty('transform', board.offset ?? 'none')
  }

  private release(isUndone = false): void {
    clearTimeout(this.down?.resting)
    this.down = undefined
    this.board.drop(isUndone)
  }
}
