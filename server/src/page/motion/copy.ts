/** A copy of a part of the page, which lies over the page and moves on its own while the page shows what comes next: of the card that the sheet comes out of or goes back into, or of the sheet that gives way to another. */
export class Copy {
  readonly of: 'card' | 'sheet'
  readonly part: HTMLElement
  private readonly scrolled: number[]

  constructor(of: 'card' | 'sheet', original: HTMLElement) {
    this.of = of
    this.part = original.cloneNode(true) as HTMLElement
    this.part.classList.remove('w-out', 'w-chosen')
    this.part.classList.add('w-copy', `w-${of}-copy`)
    for (const name of ['data-key', 'data-card', 'data-found', 'role']) this.part.removeAttribute(name)
    this.part.inert = true
    this.part.ariaHidden = 'true'
    this.scrolled = [...original.querySelectorAll('.w-sheet > *')].map(({ scrollTop }) => scrollTop)
  }

  /** The sheet in the copy of one. */
  get sheet(): HTMLElement | null {
    return this.part.querySelector('.w-sheet')
  }

  /** Lays it over the page where `style` says, scrolled as the original was. */
  lay(style: Partial<CSSStyleDeclaration>): this {
    Object.assign(this.part.style, style)
    document.body.append(this.part)
    for (const [at, child] of [...this.part.querySelectorAll('.w-sheet > *')].entries()) child.scrollTop = this.scrolled[at]
    return this
  }

  remove(): void {
    this.part.remove()
  }
}
