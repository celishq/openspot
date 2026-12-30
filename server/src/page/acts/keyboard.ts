/** What the keys do. */
export interface Keys {
  /** Does the act `name`, as a press of it on the page would; whether it could. */
  run: (name: string, given?: string) => boolean
  /** Goes one step in the direction of an arrow, or moves a card there while `isMove`; whether the arrow was taken. A held key stops at the end. */
  step: (dx: number, dy: number, isMove: boolean, isRepeat: boolean) => boolean
  /** Arranges the board while its key is down. */
  arrange: (isOn: boolean) => void
}

const ARROWS: Record<string, [dx: number, dy: number]> = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }

/** The act of each key that is pressed with ⌘ or Ctrl, and what it is given. */
const SHORTCUTS: Record<string, [name: string, given?: string]> = { Enter: ['confirm'], z: ['undo-board'], k: ['menu'], '[': ['turn', '-1'], ']': ['turn', '1'] }

/** How long the key that arranges is down before the cards show it, in milliseconds, so a shortcut of the browser doesn't. */
const HOLD = 200

/** The keyboard: which act each key does, by where the focus is, and `modifier` held down, which arranges the cards. */
export class Keyboard {
  private readonly modifier: string
  private readonly keys: Keys
  private holding?: ReturnType<typeof setTimeout>

  constructor(modifier: 'Meta' | 'Control', keys: Keys) {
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
    const isCommand = metaKey || ctrlKey
    const shortcut = isCommand && (!shiftKey || key === 'Enter') && !(key === 'z' && isTyping) ? SHORTCUTS[key.length === 1 ? key.toLowerCase() : key] : undefined
    if (shortcut) {
      event.preventDefault()
      this.keys.run(...shortcut)
    } else if (key === 'Enter' && (isFinding || active === document.body)) this.keys.run('open-chosen') && event.preventDefault()
    else if (key === 'Escape') this.keys.run('leave')
    else if (!isTyping && !isCommand && !altKey && key.length === 1 && key !== ' ') this.type(event)
    else if (ARROWS[key] && !isCommand && (!isTyping || (isFinding && ARROWS[key][1]) || (active?.closest('.w-sheet') && !shiftKey)) && this.keys.step(...ARROWS[key], shiftKey, repeat)) event.preventDefault()
  }

  /** A letter or a digit starts a search with itself in it, and a slash one with nothing in it; on an open sheet, a digit selects a button. */
  private type(event: KeyboardEvent): void {
    if (event.key === '?') this.keys.run('help')
    else if (this.keys.run('find')) {
      if (event.key === '/') event.preventDefault()
    } else if (/^[1-9]$/.test(event.key) && !event.repeat) this.keys.run('select', event.key)
  }

  private release(): void {
    clearTimeout(this.holding)
    this.keys.arrange(false)
  }
}
