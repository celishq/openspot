import { Frame } from '../../frame/frame.ts'
import type { Page } from '../page.ts'
import { stepped } from '../selection.ts'
import { menuOf } from '../spot/press.ts'
import type { State } from '../view.ts'

/** A line of the menu: what it says, and what choosing it does. */
export type MenuLine = { label: string; icon?: string; isBad?: boolean; run: () => void }

/** A point of the window. */
export type Point = { x: number; y: number }

/** The widest menu, in points. */
const WIDEST = 320

/** Where the menu of `lines` opens inside the window: at the point `at`, or else under the end of `from`. */
function menuOn(from: Element, lines: MenuLine[], at?: Point): State['menu'] {
  const { right, bottom } = from.getBoundingClientRect()
  const { x, y } = at ?? { x: right, y: bottom + 4 }
  const isOnLeft = at !== undefined && x + WIDEST < innerWidth
  const side = isOnLeft ? `left:${x}px;transform-origin:top left` : `right:${innerWidth - x}px`
  return { lines, place: `${side};top:${Math.max(8, Math.min(y, innerHeight - lines.length * 32 - 20))}px` }
}

/** The menu of the page: the actions of a card, a result, a row or the open spot, which a person asks for. */
export class Menu {
  private readonly page: Page

  constructor(page: Page) {
    this.page = page
  }

  /** Opens a menu of `lines` at a point, or under `from`; whether it has a line. */
  private open(from: Element, lines: MenuLine[], at?: Point): boolean {
    if (!lines.length) return false
    this.page.draw({ menu: menuOn(from, lines, at) })
    this.page.root.querySelector<HTMLElement>('.w-menu button')?.focus()
    return true
  }

  /** Goes from one line of the menu to the next. */
  step(dy: number, isRepeat: boolean): boolean {
    const all = [...this.page.root.querySelectorAll<HTMLElement>('.w-menu button')]
    const at = all.indexOf(document.activeElement as HTMLElement)
    const next = at < 0 ? all[0] : all[stepped(at, dy, all.length, isRepeat)]
    next?.focus()
    return next !== undefined
  }

  /** Shows the actions of what the arrows are on. */
  show(): void {
    const { chosen, root } = this.page
    const active = document.activeElement
    const part = chosen ?? (active?.closest('.w-sheet') ? active : root.querySelector('.w-sheet'))
    if (part) this.showOf(part)
  }

  /** Shows the actions of what a person pressed at a point; whether it has some. */
  showAt(target: Element, at: Point): boolean {
    if (target.closest('input, textarea, select, a, .w-menu') || this.page.board.isArranging) return false
    if (this.page.state.menu) this.page.draw({ menu: undefined })
    return this.showOf(target, at)
  }

  /** Shows the actions of what `part` lies in: a row of the open spot, or else that spot; a result; or a card. */
  private showOf(part: Element, at?: Point): boolean {
    const { isOnSheet, isOnBoard, spot, find, remote } = this.page
    const sheet = part.closest('.w-sheet')
    if (isOnSheet && spot && sheet) {
      const row = part.closest('.w-row')
      const item = row ? spot.frame.find(pressOf(row)) : undefined
      return (item !== undefined && this.open(row ?? sheet, spot.menu(item), at)) || (!spot.frame.isForm && this.open(sheet.querySelector('.w-head') ?? sheet, spot.menu(), at))
    }
    const card = isOnBoard ? part.closest<HTMLElement>('.w-card, .w-result') : null
    if (!card) return false
    const { found: id } = card.dataset
    if (id === undefined) return this.showCard(card, at)
    const name = pressOf(card)
    const found = find.found(id, name)
    return found !== undefined && this.open(card, menuOf(found.frame, remote.tomls.get(id), (press) => void this.page.open(id, `found:${id}:${name}`, press), { item: found.block, isRoot: false }), at)
  }

  /** Shows the actions of a spot on its `card`: Open, then its own, once the spot has said what they are. */
  private showCard(card: HTMLElement, at?: Point): boolean {
    const { board, remote } = this.page
    const [id, origin] = [card.querySelector<HTMLElement>('[data-open]')?.dataset.open, card.dataset.key]
    if (id === undefined) return false
    const show = (toml = remote.tomls.get(id)) => {
      const actions = menuOf(board.cards.of(id).frame ?? new Frame(''), toml, (press) => void this.page.open(id, origin, press), { isRoot: true })
      this.open(card, [{ label: 'Open', run: () => void this.page.open(id, origin) }, ...actions], at)
    }
    if (remote.tomls.get(id)) show()
    else void remote.toml(id).catch(() => undefined).then((toml) => this.page.isOnBoard && show(toml))
    return true
  }
}

/** The name of the item that a row or a result presses. */
const pressOf = (part: Element) => part.querySelector<HTMLElement>('[data-press]')?.dataset.press ?? ''
