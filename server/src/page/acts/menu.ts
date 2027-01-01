import { id } from '../../frame/blocks.ts'
import { Frame } from '../../frame/frame.ts'
import type { Page } from '../page.ts'
import { menuOf } from '../spot/press.ts'
import type { State } from '../view.ts'
import { type Arrow, lineAfter } from './arrow.ts'
import { ActionMenu, type MenuLine } from './action-menu.ts'
import { menuPlace, type Point } from './menu-place.ts'
import { textWidth } from '../text-width.ts'

const HAS_MOUSE = matchMedia('(hover: hover)').matches

/** The narrowest menu, which is as wide as the one of the app, and the widest, in points. */
const NARROW = 214
const WIDE = 320

/** What a line has beside its words: the room at both edges of the menu and of the line, its icon, and the gap before its code. */
const BESIDE = 34
const ICON = 33
const CODE = 29

/** The height of a line with the gap after it, and of the room over the first and under the last, in points. */
const LINE = 34
const ROOM = 14

/** How wide a menu of `lines` is, so that it holds still while a person searches it. */
function widthOf(lines: MenuLine[]): number {
  const beside = BESIDE + (lines.some(({ icon }) => icon) ? ICON : 0)
  return Math.min(WIDE, Math.max(NARROW, ...lines.map(({ label, code, number }) => beside + textWidth(number ? `${label} 00` : label, false) + (code ? CODE + textWidth(number ? `${code}=000` : code, false) : 0))))
}

/** What shows of `part`, as a long row is cut by the sheet that it scrolls in. */
function shownOf(part: Element): { x: number; y: number; width: number; height: number } {
  const [own, body] = [part.getBoundingClientRect(), part.closest('.w-body')?.getBoundingClientRect()]
  if (!body) return own
  const [x, y] = [Math.max(own.x, body.x), Math.max(own.y, body.y)]
  return { x, y, width: Math.min(own.right, body.right) - x, height: Math.min(own.bottom, body.bottom) - y }
}

/** Where the menu of `lines` opens for the part `from`, and at the pointer `at` when it was asked for there; `row` is the one that it acts on. */
function menuOn(from: Element, lines: MenuLine[], at?: Point, row?: string): State['menu'] {
  const actions = new ActionMenu(lines)
  const width = widthOf(lines)
  const height = (actions.shown.length + (actions.isSearched ? 1 : 0)) * LINE + ROOM
  const place = menuPlace(shownOf(from), { width, height }, { width: innerWidth, height: innerHeight }, at)
  return { actions, width, place, row }
}

/** The menu of the page: the actions of a card, a result, a row or the open spot, which a person asks for. */
export class Menu {
  private readonly page: Page

  constructor(page: Page) {
    this.page = page
  }

  private get actions(): ActionMenu | undefined {
    return this.page.state.menu?.actions
  }

  private draw(actions: ActionMenu): void {
    const { menu } = this.page.state
    if (menu) this.page.draw({ menu: { ...menu, actions } })
  }

  /** Opens a menu of `lines` at a point, or under `from`; whether it has a line. */
  private open(from: Element, lines: MenuLine[], at?: Point, name?: string): boolean {
    if (!lines.length) return false
    this.page.draw({ menu: menuOn(from, lines, at, name) })
    this.page.root.querySelector<HTMLElement>(HAS_MOUSE && this.actions?.isSearched ? '.w-ask' : '.w-menu button')?.focus({ preventScroll: true })
    return true
  }

  /** Puts `text` in the field of the menu. */
  type(text: string): void {
    if (this.actions) this.draw(this.actions.typed(text))
  }

  /** Shows `actions`, whose field is for something else now. */
  private turn(actions: ActionMenu): void {
    this.draw(actions)
    this.page.root.querySelector<HTMLElement>('.w-ask')?.focus({ preventScroll: true })
  }

  /** Leaves the field of a number for the search; whether it showed one. */
  leaveNumber(): boolean {
    const { actions } = this
    if (!actions?.takesNumber) return false
    this.turn(actions.searching())
    return true
  }

  /** Runs the `at`th line that shows, or the one that the arrows are on; one whose action takes only a number asks for it first. */
  run(at = this.actions?.at ?? 0): void {
    const { actions } = this
    const line = actions?.shown[at]
    if (actions && line?.number?.isOnly) this.turn(actions.asking(line))
    else line?.run()
  }

  /** Selects the `at`th line that shows, which the pointer is on. */
  point(at: number): void {
    const { actions } = this
    if (!actions) return
    if (!actions.isSearched) this.page.root.querySelectorAll<HTMLElement>('.w-menu button')[at]?.focus()
    else if (actions.at !== at) this.draw(actions.selecting(at))
  }

  /** Goes from one line of the menu to the next; the focus stays in its field. */
  step(arrow: Arrow): boolean {
    const { actions } = this
    if (actions && document.activeElement?.matches('.w-ask')) {
      const { length } = actions.shown
      if (length) this.draw(actions.selecting(lineAfter(actions.at, arrow, length)))
      this.page.root.querySelector('.w-at')?.scrollIntoView({ block: 'nearest' })
      return true
    }
    const all = [...this.page.root.querySelectorAll<HTMLElement>('.w-menu button')]
    const at = all.indexOf(document.activeElement as HTMLElement)
    const next = at < 0 ? all[0] : all[lineAfter(at, arrow, all.length)]
    next?.focus()
    return next !== undefined
  }

  /** Shows the actions of what the arrows are on, or were on before a press of the key hint took the focus. */
  show(): void {
    const { chosen, root } = this.page
    const active = document.activeElement
    const row = active?.matches('.w-search') ? this.page.spot?.firstRow : active?.closest('.w-sheet') ? undefined : this.page.spot?.chosenRow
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
      const isAlone = item !== undefined && (at !== undefined || !spot.selected?.size) && !spot.selected?.has(id(item))
      return (item !== undefined && this.open(row ?? sheet, spot.menu(item, isAlone), at, isAlone || at ? id(item) : undefined)) || (!spot.frame.isForm && this.open(sheet.querySelector('.w-head') ?? sheet, spot.menu(), at))
    }
    const card = isOnBoard ? part.closest<HTMLElement>('.w-card, .w-result') : null
    if (!card) return false
    const { found: owner } = card.dataset
    if (owner === undefined) return this.showCard(card, at)
    const name = pressOf(card)
    const found = find.found(owner, name)
    return found !== undefined && this.open(card, menuOf(found.frame, remote.tomls.get(owner), (press) => void this.page.open(owner, `found:${owner}:${name}`, press), { rows: [found.block], isRoot: false }), at)
  }

  /** Shows the actions of a spot on its `card`: Open, then its own, once the spot has said what they are. */
  private showCard(card: HTMLElement, at?: Point): boolean {
    const { board, remote } = this.page
    const [spot, origin] = [card.querySelector<HTMLElement>('[data-open]')?.dataset.open, card.dataset.key]
    if (spot === undefined) return false
    const show = (toml = remote.tomls.get(spot)) => {
      const actions = menuOf(board.cards.of(spot).frame ?? new Frame(''), toml, (press) => void this.page.open(spot, origin, press), { isRoot: true })
      this.open(card, [{ label: 'Open', run: () => void this.page.open(spot, origin) }, ...actions], at)
    }
    if (remote.tomls.get(spot)) show()
    else void remote.toml(spot).catch(() => undefined).then((toml) => this.page.isOnBoard && show(toml))
    return true
  }
}

/** The name of the item that a row or a result presses. */
const pressOf = (part: Element) => part.querySelector<HTMLElement>('[data-press]')?.dataset.press ?? ''
