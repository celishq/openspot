import type { Entry, State } from './view.ts'

/** A line of the menu, and what choosing it does. */
export type Choice = { entry: Entry; run: () => void }

/** The menu that is open, and what each of its lines does. */
export class Menu {
  private choices: Choice[] = []
  private readonly root: HTMLElement
  private readonly draw: (change: Partial<State>) => void

  constructor(root: HTMLElement, draw: (change: Partial<State>) => void) {
    this.root = root
    this.draw = draw
  }

  /** Opens `choices` under `from`. */
  open(from: HTMLElement, choices: Choice[]): void {
    this.choices = choices
    const { right, bottom } = from.getBoundingClientRect()
    const top = Math.max(8, Math.min(bottom + 4, innerHeight - choices.length * 32 - 20))
    this.draw({ menu: { entries: choices.map(({ entry }) => entry), right: innerWidth - right, top } })
    this.root.querySelector<HTMLElement>('.w-menu button')?.focus()
  }

  choose(at: number): void {
    this.choices[at]?.run()
  }
}
