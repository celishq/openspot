import { Frame } from '../../frame/frame.ts'
import type { Page } from '../page.ts'
import { menuOf } from '../spot/press.ts'
import type { State } from '../view.ts'
import { type Arrow, lineAfter } from './arrow.ts'
import { isSearched, linesFor, type MenuLine } from './menu-lines.ts'

/** A point of the window. */
export type Point = { x: number; y: number }

const HAS_MOUSE = matchMedia('(hover: hover)').matches

/** The widest menu, in points. */
const WIDEST = 320

/** Where the menu of `lines` opens inside the window: at the point `at`, or else under the end of `from`. */
function menuOn(from: Element, lines: MenuLine[], at?: Point): State['menu'] {
  const { right, bottom } = from.getBoundingClientRect()
  const { x, y } = at ?? { x: right, y: bottom + 4 }
  const isOnLeft = at !== undefined && x + WIDEST < innerWidth
  const side = isOnLeft ? `left:${x}px;transform-origin:top left` : `right:${innerWidth - x}px`
  const tall = linesFor(lines, '').length * 32 + (isSearched(lines) ? 40 : 0) + 20
  const top = Math.max(8, Math.min(y, innerHeight - tall))
  return { lines, place: `${side};top:${top}px;max-height:${innerHeight - top - 8}px`, query: '', at: 0 }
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
    this.page.root.querySelector<HTMLElement>(HAS_MOUSE && isSearched(lines) ? '.w-ask' : '.w-menu button')?.focus({ preventScroll: true })
    return true
  }

  /** Shows the lines that `query` finds. */
  type(query: string): void {
    const { menu } = this.page.state
    if (menu) this.page.draw({ menu: { ...menu, query, at: 0 } })
  }

  /** Runs the `at`th line that shows, or the one that the arrows are on. */
  run(at = this.page.state.menu?.at ?? 0): void {
    const { menu } = this.page.state
    if (menu) linesFor(menu.lines, menu.query)[at]?.run()
  }

  /** Goes from one line of the menu to the next; the focus stays in its search. */
  step(arrow: Arrow): boolean {
    const { menu } = this.page.state
    if (menu && document.activeElement?.matches('.w-ask')) {
      const { length } = linesFor(menu.lines, menu.query)
      if (length) this.page.draw({ menu: { ...menu, at: lineAfter(menu.at, arrow, length) } })
      this.page.root.querySelector('.w-at')?.scrollIntoView({ block: 'nearest' })
      return true
    }
    const all = [...this.page.root.querySelectorAll<HTMLElement>('.w-menu button')]
    const at = all.indexOf(document.activeElement as HTMLElement)
    const next = at < 0 ? all[0] : all[lineAfter(at, arrow, all.length)]
    next?.focus()
    return next !== undefined
  }

  /** Shows the actions of what the arrows are on. */
  show(): void {
    const { chosen, root } = this.page
    const active = document.activeElement
    const row = active?.matches('.w-search') ? this.page.spot?.firstRow : undefined
    const part = chosen ?? row ?? (active?.closest('.w-sheet') ? active : root.querySelector('.w-sheet'))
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
    return found !== undefined && this.open(card, menuOf(found.frame, remote.tomls.get(id), (press) => void this.page.open(id, `found:${id}:${name}`, press), { rows: [found.block], isRoot: false }), at)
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
