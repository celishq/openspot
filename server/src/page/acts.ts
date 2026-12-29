import { Frame } from '../frame/frame.ts'
import { ActionsPress } from './actions-press.ts'
import { Hand } from './board/hand.ts'
import { Keyboard, type Keys } from './keyboard.ts'
import { type MenuLine, menuOn, type Point } from './menu.ts'
import type { Page } from './page.ts'
import { menuOf } from './spot/press.ts'
import { nameOf, Stops } from './spot/stops.ts'

/** How long a person stops typing before the page runs it, in milliseconds. */
const TYPING = 300

/** The attributes that a press may have in place of a `data-act`: each is the name of an act, and holds what the act is given. */
const GIVEN = ['entry', 'copy', 'turn', 'hide', 'show', 'whole', 'open', 'press']
const PRESSED = ['[data-act]:not(form)', ...GIVEN.map((name) => `[data-${name}]`)].join()

/** Everything that a person may do on the page, by name, and the presses, the keys and the controls that do it. */
export class Acts implements Keys {
  private readonly page: Page
  private readonly hand: Hand
  private readonly stops: Stops
  private typing?: ReturnType<typeof setTimeout>

  /** What each act does with what it is given, and with the part it was pressed on; only `false` says that it could not. */
  private readonly all: Record<string, (given: string, from: HTMLElement) => unknown> = {
    'sign-in': () => void this.page.signIn(),
    new: () => this.page.draw({ screen: 'join', error: undefined }),
    door: () => this.page.close('sign-in'),
    'sign-out': () => location.replace(location.pathname),
    again: () => void this.page.again(),
    copy: (line) => void navigator.clipboard.writeText(line).then(() => this.page.toasts.show({ words: 'Copied.' }), () => this.page.toasts.show({ words: 'Select the line and copy it.', isBad: true })),

    edit: () => this.page.edit(),
    hide: (id) => this.page.board.hide(id),
    show: (id) => this.page.board.show(id),
    reset: () => this.page.board.reset(),
    'undo-board': () => !this.page.spot && this.page.board.undo(),

    find: () => this.find(),
    whole: (id) => this.page.find.showAll(id),
    open: (id, from) => void this.page.open(id, from.closest<HTMLElement>('[data-key]')?.dataset.key),
    'open-chosen': () => this.openChosen(),

    press: (name, from) => (foundBy(from) === undefined ? this.page.spot?.pressed(name) : this.openFound(foundBy(from) ?? '', name)),
    turn: (by) => this.page.isOnSheet && this.page.spot?.sheets.turn(Number(by)),
    select: (at) => this.page.isOnSheet && this.stops.select(Number(at)),
    confirm: () => this.confirm(),
    undo: () => this.page.toasts.undo(),

    menu: () => this.showActions(),
    entry: (at) => this.page.state.menu?.lines[Number(at)]?.run(),

    help: () => this.page.draw({ over: 'keys' }),
    person: () => this.page.draw({ over: 'person' }),
    'close-over': () => this.page.draw({ over: undefined }),
    'close-spot': () => void this.page.shut(),
    leave: () => this.leave(),
  }

  constructor(page: Page) {
    this.page = page
    this.hand = new Hand(page.root, page.board, () => page.draw())
    this.stops = new Stops(page.root)
  }

  listen(modifier: 'Meta' | 'Control'): void {
    const { root } = this.page
    this.hand.listen()
    new ActionsPress(root, (target, at) => this.showActionsAt(target, at)).listen()
    new Keyboard(modifier, this).listen()
    root.addEventListener('click', ({ target }) => target instanceof Element && this.pressed(target))
    root.addEventListener('focusin', ({ target }) => (target as HTMLElement).closest('.w-sheet') && this.page.spot?.chose(nameOf(target as HTMLElement)))
    root.addEventListener('submit', (event) => {
      event.preventDefault()
      this.submit(event.target as HTMLFormElement)
    })
    root.addEventListener('input', ({ target }) => this.typed(target as HTMLInputElement))
    root.addEventListener('change', ({ target }) => (target as HTMLInputElement).matches('[type=range]') && !(target as HTMLElement).closest('form') && this.page.spot?.changed(target as HTMLInputElement))
  }

  run(name: string, given = '', from = this.page.root): boolean {
    return this.all[name]?.(given, from) !== false
  }

  step(dx: number, dy: number, isMove: boolean): boolean {
    const { page } = this
    if (page.state.menu) return dy !== 0 && this.stepMenu(dy)
    if (page.isOnSheet) return this.stops.step(dx, dy)
    if (!page.isOnBoard) return false
    if (!page.state.results) page.board.step(dx, dy, isMove)
    else if (dy) page.find.step(dy)
    page.chosen?.scrollIntoView({ block: 'nearest' })
    return true
  }

  arrange(isOn: boolean): void {
    const { board, isOnBoard, state } = this.page
    if (board.isKeyDown === isOn || (isOn && (!isOnBoard || state.results))) return
    board.isKeyDown = isOn
    this.page.draw()
  }

  /** Selects the row or the button of the open sheet that the person last had there, or its first. */
  rest(): void {
    this.stops.rest(this.page.spot?.chosen)
  }

  private pressed(target: Element): void {
    if (this.page.state.menu && !target.closest('.w-menu')) this.page.draw({ menu: undefined })
    const from = target.closest<HTMLElement>(PRESSED)
    if (!from) return
    const name = from.dataset.act ?? GIVEN.find((each) => from.dataset[each] !== undefined) ?? ''
    this.run(name, from.dataset[name], from)
  }

  private submit(form: HTMLFormElement): void {
    if (form.dataset.act === 'join') void this.page.signIn(form.querySelector<HTMLInputElement>('[data-name]')?.value.trim() || 'Me')
    else void this.page.spot?.submit(form)
  }

  private typed(control: HTMLInputElement): void {
    const { board, find, spot, state } = this.page
    if (control.dataset.name !== undefined) state.name = control.value
    if (control.dataset.find !== undefined) {
      board.isEditing = false
      find.type(control.value)
    }
    const isSearch = control.dataset.search !== undefined
    if (!isSearch && control.dataset.field === undefined) return
    if (control.closest('form')) {
      spot?.changed(control)
      return
    }
    clearTimeout(this.typing)
    const run = () => (isSearch ? void this.page.spot?.sheets.search(control.value) : this.page.spot?.changed(control))
    if (control.matches('.w-text')) this.typing = setTimeout(run, isSearch ? 0 : TYPING)
    else if (control.type !== 'range') run()
  }

  /** Opens a menu of `lines` at a point, or under `from`; whether it has a line. */
  private openMenu(from: Element, lines: MenuLine[], at?: Point): boolean {
    if (!lines.length) return false
    this.page.draw({ menu: menuOn(from, lines, at) })
    this.page.root.querySelector<HTMLElement>('.w-menu button')?.focus()
    return true
  }

  /** Goes from one line of the menu to the next. */
  private stepMenu(dy: number): boolean {
    const all = [...this.page.root.querySelectorAll<HTMLElement>('.w-menu button')]
    const at = all.indexOf(document.activeElement as HTMLElement)
    const next = at < 0 ? all[0] : all[at + dy]
    next?.focus()
    return next !== undefined
  }

  /** Shows the actions of what the arrows are on. */
  private showActions(): void {
    const { chosen, root } = this.page
    const active = document.activeElement
    const part = chosen ?? (active?.closest('.w-sheet') ? active : root.querySelector('.w-sheet'))
    if (part) this.showActionsOf(part)
  }

  /** Shows the actions of what a person pressed at a point; whether it has some. */
  private showActionsAt(target: Element, at: Point): boolean {
    if (target.closest('input, textarea, select, a, .w-menu') || this.page.board.isArranging) return false
    if (this.page.state.menu) this.page.draw({ menu: undefined })
    return this.showActionsOf(target, at)
  }

  /** Shows the actions of what `part` lies in: a row of the open spot, or else that spot; a result; or a card. */
  private showActionsOf(part: Element, at?: Point): boolean {
    const { isOnSheet, isOnBoard, spot, find, remote } = this.page
    const sheet = part.closest('.w-sheet')
    if (isOnSheet && spot && sheet) {
      const row = part.closest('.w-row')
      const item = row ? spot.frame.find(pressOf(row)) : undefined
      return (item !== undefined && this.openMenu(row ?? sheet, spot.menu(item), at)) || (!spot.frame.isForm && this.openMenu(sheet.querySelector('.w-head') ?? sheet, spot.menu(), at))
    }
    const card = isOnBoard ? part.closest<HTMLElement>('.w-card, .w-result') : null
    if (!card) return false
    const { found: id } = card.dataset
    if (id === undefined) return this.showCardActions(card, at)
    const name = pressOf(card)
    const found = find.found(id, name)
    return found !== undefined && this.openMenu(card, menuOf(found.frame, remote.tomls.get(id), (press) => void this.page.open(id, `found:${id}:${name}`, press), { item: found.block, isRoot: false }), at)
  }

  /** Shows the actions of a spot on its `card`: Open, then its own, once the spot has said what they are. */
  private showCardActions(card: HTMLElement, at?: Point): boolean {
    const { board, remote } = this.page
    const [id, origin] = [card.querySelector<HTMLElement>('[data-open]')?.dataset.open, card.dataset.key]
    if (id === undefined) return false
    const show = (toml = remote.tomls.get(id)) => {
      const actions = menuOf(board.cards.of(id).frame ?? new Frame(''), toml, (press) => void this.page.open(id, origin, press), { isRoot: true })
      this.openMenu(card, [{ label: 'Open', run: () => void this.page.open(id, origin) }, ...actions], at)
    }
    if (remote.tomls.get(id)) show()
    else void remote.toml(id).catch(() => undefined).then((toml) => this.page.isOnBoard && show(toml))
    return true
  }

  private openFound(id: string, name: string): void {
    const block = this.page.find.found(id, name)?.block
    if (block) void this.page.open(id, `found:${id}:${name}`, { block, item: block, fallback: 'press' })
  }

  /** Opens what is chosen; while a person types, only once the results are those of the text. */
  private openChosen(): boolean {
    const { chosen, board, find } = this.page
    if (!chosen || board.isArranging || !find.isSettled) return false
    chosen.querySelector<HTMLElement>('.w-face')?.click()
    return true
  }

  /** Brings the person to the search of the board, or of the sheet in front; whether it has one. */
  private find(): boolean {
    const { isOnBoard, isOnSheet, root } = this.page
    const search = isOnBoard || isOnSheet ? root.querySelector<HTMLElement>(isOnBoard ? '.w-find' : '.w-search') : null
    search?.focus()
    return search !== null
  }

  /** Sends the form that is shown, or else presses the main button of the open spot. */
  private confirm(): void {
    const { root, spot, isOnSheet, state } = this.page
    const form = state.isShutting ? null : root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    else if (isOnSheet && spot) spot.confirm()
    else this.openChosen()
  }

  /** Leaves what is in front: a held card, the menu, a sheet, the open spot, or the edit of the board. */
  private leave(): void {
    const { page } = this
    if (this.hand.cancel()) return
    if (page.state.menu) {
      ;(document.activeElement as HTMLElement | null)?.blur()
      page.draw({ menu: undefined })
    } else if (page.state.over) page.draw({ over: undefined })
    else if (page.spot?.isDeep) page.spot.sheets.back()
    else if (page.spot) void page.shut()
    else if (page.find.query) page.find.type('')
    else if (page.board.isEditing) page.edit()
  }
}

/** The spot whose search found what `from` is on, if one did. */
const foundBy = (from: HTMLElement) => from.closest<HTMLElement>('[data-found]')?.dataset.found

/** The name of the item that a row or a result presses. */
const pressOf = (part: Element) => part.querySelector<HTMLElement>('[data-press]')?.dataset.press ?? ''
