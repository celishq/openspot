import type { Toast } from './view.ts'

/** How long a press that can be undone waits, and how long a toast stays, in milliseconds. */
const UNDO = 5000
const STAYS = 4000

/** The one toast at the foot of the page, which `draw` shows or takes away. */
export class Toasts {
  private readonly draw: (toast?: Toast) => void
  private count = 0
  private leaving?: ReturnType<typeof setTimeout>
  private answered?: (isUndone: boolean) => void

  constructor(draw: (toast?: Toast) => void) {
    this.draw = draw
  }

  show(toast: Omit<Toast, 'id'>, stays = STAYS): void {
    clearTimeout(this.leaving)
    this.draw({ id: ++this.count, ...toast })
    this.leaving = setTimeout(() => this.draw(), stays)
  }

  /** Waits while a person may undo `words`; whether they let it go on. */
  async waits(words: string): Promise<boolean> {
    this.show({ words, waits: UNDO }, UNDO)
    const isUndone = await new Promise<boolean>((resolve) => {
      this.answered = resolve
      setTimeout(() => resolve(false), UNDO)
    })
    this.answered = undefined
    if (isUndone) this.draw()
    return !isUndone
  }

  /** Takes back the press that waits; whether one did. */
  undo(): boolean {
    const { answered } = this
    answered?.(true)
    return answered !== undefined
  }
}
