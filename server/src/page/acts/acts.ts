import { Hand } from '../board/hand.ts'
import type { Page } from '../page.ts'
import { nameOf, Stops } from '../spot/stops.ts'
import { ActionsPress } from './actions-press.ts'
import type { Arrow } from './arrow.ts'
import { FileDrop } from './file-drop.ts'
import { Keyboard, type Keys } from './keyboard.ts'
import { Menu } from './menu.ts'
import type { Wallpapers } from '../wallpaper/wallpapers.ts'

/** How long a person stops typing before the page runs it, in milliseconds. */
const TYPING = 300

/** The attributes that a press may have in place of a `data-act`: each is the name of an act, and holds what the act is given. */
const GIVEN = ['entry', 'copy', 'turn', 'hide', 'show', 'whole', 'open', 'press', 'sort', 'resend', 'remove', 'wall']
const PRESSED = ['[data-act]:not(form)', ...GIVEN.map((name) => `[data-${name}]`)].join()

/** Everything that a person may do on the page, by name, and the presses, the keys and the controls that do it. */
export class Acts implements Keys {
  private readonly page: Page
  private readonly hand: Hand
  private readonly stops: Stops
  private readonly menu: Menu
  private typing?: ReturnType<typeof setTimeout>

  /** What each act does with what it is given, and with the part it was pressed on; only `false` says that it could not. */
  private readonly all: Record<string, (given: string, from: HTMLElement) => unknown> = {
    'sign-in': () => void this.page.signIn(),
    new: () => this.page.draw({ screen: 'join', error: undefined }),
    door: () => this.page.close('sign-in'),
    again: () => void this.page.again(),
    copy: (line) => this.page.copy(line),

    edit: () => this.page.toggle('edit'),
    wallpapers: () => this.page.toggle('wallpapers'),
    wall: (id) => this.paper((all) => all.choose(id)),
    'remove-photo': () => this.paper((all) => all.removePhoto()),
    hide: (id) => this.page.board.hide(id),
    show: (id) => this.page.board.show(id),
    reset: () => this.page.board.reset(),
    'undo-board': () => !this.page.spot && this.page.board.undo(),

    find: () => this.find(),
    whole: (id) => this.page.find.showAll(id),
    open: (id, from) => void this.page.open(id, from.closest<HTMLElement>('[data-key]')?.dataset.key),
    'open-chosen': () => this.openChosen(),

    press: (name, from) => (foundBy(from) === undefined ? this.page.spot?.pressed(name) : this.openFound(foundBy(from) ?? '', name)),
    resend: (id) => this.page.spot?.sheets.flow.shown?.files?.send(Number(id)),
    remove: (id) => this.page.spot?.sheets.flow.shown?.files?.remove(Number(id)),
    retry: () => void this.page.spot?.sheets.retry(),
    sort: (key) => void this.page.spot?.sheets.sortBy(key),
    turn: (by) => this.page.isOnSheet && this.page.spot?.sheets.turn(Number(by)),
    select: (at) => this.page.isOnSheet && this.stops.select(Number(at)),
    confirm: () => this.confirm(),
    undo: () => this.page.toasts.undo(),

    unselect: () => this.page.spot?.unselect(),
    'select-all': () => this.page.isOnSheet && this.page.spot?.selectAll() === true,
    menu: () => this.menu.show(),
    entry: (at) => this.menu.run(Number(at)),
    'leave-number': () => this.menu.leaveNumber(),
    pick: () => this.pick(),
    'press-first': () => this.page.isOnSheet && this.pressFirst(),

    help: () => this.page.draw({ over: 'keys' }),
    'close-over': () => this.page.draw({ over: undefined }),
    'close-spot': () => void this.page.shut(),
    leave: () => this.leave(),
  }

  constructor(page: Page) {
    this.page = page
    this.hand = new Hand(page.root, page.board, () => page.draw())
    this.stops = new Stops(page.root)
    this.menu = new Menu(page)
  }

  listen(modifier: 'Meta' | 'Control'): void {
    const { root } = this.page
    this.hand.listen()
    new ActionsPress(root, (target, at) => this.menu.showAt(target, at)).listen()
    new Keyboard(modifier, this).listen()
    root.addEventListener('scroll', () => this.page.reach(), { capture: true, passive: true })
    root.addEventListener('click', ({ target }) => target instanceof Element && this.pressed(target))
    root.addEventListener('pointermove', ({ target, pointerType }) => {
      const line = pointerType === 'mouse' && (target as Element).closest<HTMLElement>('[data-entry]')
      if (line) this.menu.point(Number(line.dataset.entry))
    })
    root.addEventListener('focusin', ({ target }) => (target as HTMLElement).closest('.w-sheet') && this.page.spot?.chose(nameOf(target as HTMLElement)))
    root.addEventListener('submit', (event) => {
      event.preventDefault()
      this.submit(event.target as HTMLFormElement)
    })
    new FileDrop(root, (field, files) => this.page.spot?.addFiles(field, files)).listen()
    root.addEventListener('input', ({ target }) => this.typed(target as HTMLInputElement))
    root.addEventListener('change', ({ target }) => this.photo(target as HTMLInputElement))
    root.addEventListener('change', ({ target }) => (target as HTMLInputElement).matches('[type=range]') && !(target as HTMLElement).closest('form') && this.page.spot?.changed(target as HTMLInputElement))
  }

  run(name: string, given = '', from = this.page.root): boolean {
    return this.all[name]?.(given, from) !== false
  }

  step(arrow: Arrow): boolean {
    const { page } = this
    if (page.state.menu) return arrow.dy !== 0 && this.menu.step(arrow)
    if (page.isOnSheet) return this.stepOnSheet(arrow)
    if (!page.isOnBoard) return false
    if (!page.state.results) page.board.step(arrow)
    else if (arrow.dy) page.find.step(arrow)
    page.chosen?.scrollIntoView({ block: 'nearest' })
    return true
  }

  /** Goes along the open sheet; a list that takes a selection adds the row that a held Shift leaves and the one that it reaches. */
  private stepOnSheet(arrow: Arrow): boolean {
    const { spot } = this.page
    const from = nameOf(document.activeElement as HTMLElement)
    if (!this.stops.step(arrow)) return false
    const to = nameOf(document.activeElement as HTMLElement)
    if (arrow.isMove && arrow.dy) for (const name of [from, to]) if (name !== undefined) spot?.select(name, { adds: true })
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
    if (form.dataset.act === 'entry-at') this.menu.run()
    else if (form.dataset.act === 'join') void this.page.signIn(form.querySelector<HTMLInputElement>('[data-name]')?.value.trim() || 'Me')
    else void this.page.spot?.submit(form)
  }

  /** Presses the first row that the search of the open sheet leaves; whether there is one. */
  private pressFirst(): boolean {
    const row = this.page.spot?.firstRow?.querySelector<HTMLElement>('[data-press]')
    row?.click()
    return Boolean(row)
  }

  /** Opens the menu of the field that has the focus; whether the browser lets a page do that. */
  private pick(): boolean {
    const menu = document.activeElement as HTMLSelectElement
    if (!menu.showPicker) return false
    menu.showPicker()
    return true
  }

  private paper(change: (all: Wallpapers) => void): void {
    change(this.page.state.wallpapers)
    this.page.draw()
  }

  /** Takes the photo that a person chose in `control`, which can take the same one again. */
  private photo(control: HTMLInputElement): void {
    const file = control.dataset.wallPhoto === undefined ? undefined : control.files?.[0]
    if (!file) return
    void this.page.addPhoto(file)
    control.value = ''
  }

  private typed(control: HTMLInputElement): void {
    const { board, find, spot, state } = this.page
    if (control.dataset.name !== undefined) state.name = control.value
    if (control.dataset.wallColor !== undefined) this.paper((all) => all.addColor(control.value))
    if (control.dataset.find !== undefined) {
      board.side = undefined
      find.type(control.value)
    }
    if (control.dataset.ask !== undefined) this.menu.type(control.value)
    if (control.dataset.search !== undefined) void spot?.sheets.search(control.value)
    if (control.dataset.field === undefined) return
    if (control.closest('form')) {
      const boxes = [...(control.closest('[data-asked]')?.querySelectorAll('input') ?? [])]
      if (boxes.length) boxes[0].required = !boxes.some(({ checked }) => checked)
      spot?.changed(control)
      return
    }
    clearTimeout(this.typing)
    const run = () => this.page.spot?.changed(control)
    if (control.matches('.w-text')) this.typing = setTimeout(run, TYPING)
    else if (control.type !== 'range') run()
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

  /** Leaves what is in front: a held card, the menu, a sheet, the open spot, or the list beside the board. */
  private leave(): void {
    const { page } = this
    if (this.hand.cancel()) return
    if (this.menu.leaveNumber()) return
    if (page.state.menu) {
      ;(document.activeElement as HTMLElement | null)?.blur()
      page.draw({ menu: undefined })
    } else if (page.state.over) page.draw({ over: undefined })
    else if (page.spot?.unselect()) return
    else if (page.spot?.isDeep) page.spot.sheets.back()
    else if (page.spot) void page.shut()
    else if (page.find.query) page.find.type('')
    else if (page.board.side) page.toggle(page.board.side)
  }
}

/** The spot whose search found what `from` is on, if one did. */
const foundBy = (from: HTMLElement) => from.closest<HTMLElement>('[data-found]')?.dataset.found
