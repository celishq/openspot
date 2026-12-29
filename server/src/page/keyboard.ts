/** What the keys of the page do. A step says the direction of its arrow, and whether Shift is down too; it answers whether it was taken. */
export interface Keys {
  confirm: () => void
  leave: () => void
  step: (dx: number, dy: number, isMove: boolean) => boolean
  /** Opens what the arrows are on; whether there was one. */
  open: () => boolean
  arrange: (isOn: boolean) => void
  undo: () => void
  /** Brings the person to the search of the board; whether it could. */
  find: () => boolean
  actions: () => void
  /** Goes `by` pages of the open spot forward, or back. */
  turn: (by: number) => void
  /** Selects the button that is the `at`th on the open sheet. */
  choose: (at: number) => void
  help: () => void
}

const ARROWS: Record<string, [dx: number, dy: number]> = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }

/** How long the key that arranges is down before the cards show it, in milliseconds, so a shortcut of the browser doesn't. */
const HOLD = 200

/** The keyboard: ⌘↩ or Ctrl ↩ confirms, Escape leaves, the arrows step through the cards or the rows, a letter searches, and `modifier` held down arranges the cards. */
export class Keyboard {
  private readonly root: HTMLElement
  private readonly modifier: string
  private readonly keys: Keys
  private holding?: ReturnType<typeof setTimeout>

  constructor(root: HTMLElement, modifier: 'Meta' | 'Control', keys: Keys) {
    this.root = root
    this.modifier = modifier
    this.keys = keys
  }

  listen(): void {
    addEventListener('keydown', (event) => this.press(event))
    addEventListener('keyup', (event) => event.key === this.modifier && this.release())
    addEventListener('blur', () => this.release())
  }

  private press(event: KeyboardEvent): void {
    const { key, repeat, metaKey, ctrlKey, altKey, shiftKey } = event
    const active = document.activeElement
    const isFinding = active?.matches('.w-find') === true
    const isTyping = active?.matches('input, textarea, select') === true && !(isFinding && !(active as HTMLInputElement).value)
    if (key === this.modifier) {
      if (!repeat && (!isTyping || isFinding)) this.holding = setTimeout(() => this.keys.arrange(true), HOLD)
      return
    }
    this.release()
    if (key === 'Enter' && (metaKey || ctrlKey)) this.keys.confirm()
    else if (key === 'Enter' && (isFinding || active === document.body)) this.keys.open() && event.preventDefault()
    else if (key === 'Escape') this.keys.leave()
    else if (key.toLowerCase() === 'z' && (metaKey || ctrlKey) && !shiftKey && !isTyping) this.keys.undo()
    else if (key.toLowerCase() === 'k' && (metaKey || ctrlKey) && !shiftKey) {
      event.preventDefault()
      this.keys.actions()
    } else if ((key === '[' || key === ']') && (metaKey || ctrlKey) && !shiftKey) {
      event.preventDefault()
      this.keys.turn(key === '[' ? -1 : 1)
    } else if (!isTyping && !metaKey && !ctrlKey && !altKey && key.length === 1 && key !== ' ') this.type(event)
    else if (ARROWS[key] && !metaKey && !ctrlKey && (!isTyping || (isFinding && ARROWS[key][1]) || (active?.closest('.w-sheet') && !shiftKey)) && this.keys.step(...ARROWS[key], shiftKey)) event.preventDefault()
    else if (key === 'ArrowDown' || key === 'ArrowUp') this.walk(event)
  }

  /** A letter or a digit starts a search with itself in it, and a slash one with nothing in it; on an open sheet, a digit selects a button. */
  private type(event: KeyboardEvent): void {
    if (event.key === '?') this.keys.help()
    else if (this.keys.find()) {
      if (event.key === '/') event.preventDefault()
    } else if (/^[1-9]$/.test(event.key) && !event.repeat) this.keys.choose(Number(event.key))
  }

  private release(): void {
    clearTimeout(this.holding)
    this.keys.arrange(false)
  }

  /** Goes from one line of the menu to the next. */
  private walk(event: KeyboardEvent): void {
    const active = document.activeElement
    const all = [...this.root.querySelectorAll<HTMLElement>('.w-menu button')]
    const at = all.indexOf(active as HTMLElement)
    const next = at < 0 ? all[0] : all[at + (event.key === 'ArrowDown' ? 1 : -1)]
    if (!next) return
    event.preventDefault()
    next.focus()
  }
}
