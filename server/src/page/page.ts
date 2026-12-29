import { Frame } from '../frame/frame.ts'
import { npub } from '../nostr/key.ts'
import { RemoteSpots } from './remote-spots.ts'
import { Session } from './sign-in/session.ts'
import { type MenuLine, menuUnder } from './menu.ts'
import { page, type State } from './view.ts'
import { Fields } from './spot/fields.ts'
import { Hand } from './board/hand.ts'
import { KeptSheets } from './spot/kept-sheets.ts'
import { Keyboard } from './keyboard.ts'
import { LiveBoard, PHONE } from './board/live-board.ts'
import { LiveSearch } from './search/live-search.ts'
import { messageOf } from './message.ts'
import { morph } from './drawing/morph.ts'
import { Motion } from './drawing/motion.ts'
import { setTimes } from './drawing/spring.ts'
import { OpenSpot, type Surroundings } from './spot/open-spot.ts'
import { passkeys } from './sign-in/passkeys.ts'
import { menuOf, type Press } from './spot/press.ts'
import { nameOf, Stops } from './spot/stops.ts'
import { Toasts } from './toasts.ts'

/** How long a person stops typing before the page runs it, in milliseconds. */
const TYPING = 300

/** Whether a person points here with a mouse, so a field in focus brings up no keyboard over the page. */
const HAS_MOUSE = matchMedia('(hover: hover)').matches

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgent)

const NAME = 'openspot.name'

/** The page of a server in a browser: the sign-in, the spots a person may run, and the one that is open. */
class Page implements Surroundings {
  readonly root: HTMLElement
  readonly motion: Motion
  readonly fields: Fields
  readonly toasts = new Toasts((toast) => this.draw({ toast }))
  readonly remote = new RemoteSpots(location.origin)
  readonly kept = new KeptSheets()
  private readonly board = new LiveBoard(this.remote, () => this.draw())
  private readonly find = new LiveSearch(this.remote, this.board, () => this.draw())
  private readonly hand: Hand
  private readonly stops: Stops
  private spot?: OpenSpot
  private typing?: ReturnType<typeof setTimeout>
  private readonly state: State = { host: location.host, screen: 'loading', query: '', isShowingKeys: false, isShutting: false, isPhone: false, isBusy: false, name: localStorage.getItem(NAME) ?? '', now: Date.now() }

  /** What each press of the page's own buttons does, by its `data-act`. */
  private readonly acts: Record<string, (from: HTMLElement) => void> = {
    'sign-in': () => void this.signIn(),
    have: () => void this.signIn(),
    new: () => this.draw({ screen: 'join', error: undefined }),
    door: () => this.close('sign-in'),
    'sign-out': () => location.replace(location.pathname),
    again: () => void this.load(),
    copy: (from) => void navigator.clipboard.writeText(from.dataset.copy ?? '').then(() => this.toasts.show({ words: 'Copied.' }), () => this.toasts.show({ words: 'Select the line and copy it.', isBad: true })),
    undo: () => this.toasts.undo(),
    turn: (from) => this.spot?.turn(Number(from.dataset.by)),
    spots: () => void this.shut(),
    edit: () => this.edit(),
    'undo-board': () => this.board.undo(),
    reset: () => this.board.reset(),
    actions: (from) => this.openSpotMenu(from),
    keys: () => this.draw({ isShowingKeys: !this.state.isShowingKeys }),
  }

  constructor(root: HTMLElement) {
    this.root = root
    this.motion = new Motion(root)
    this.fields = new Fields(root)
    this.stops = new Stops(root)
    this.hand = new Hand(root, this.board, () => this.draw())
  }

  async start(): Promise<void> {
    setTimes(document.documentElement.style)
    this.listen()
    await this.load()
    setInterval(() => {
      if (!this.spot?.frame.countsDown && !this.board.countsDown) return
      this.state.now = Date.now()
      this.draw()
    }, 1000)
  }

  get isBusy(): boolean {
    return this.state.isBusy
  }

  /** Whether nothing lies over the board or its results. */
  private get isOnBoard(): boolean {
    return this.state.screen === 'spots' && !this.spot && !this.state.menu && !this.state.isShowingKeys
  }

  /** Whether a sheet is in front, with nothing over it. */
  private get isOnSheet(): boolean {
    return this.spot?.isOpen === true && !this.state.menu && !this.state.isShowingKeys && !this.state.isShutting
  }

  draw(change: Partial<State> = {}): void {
    const { spot } = this
    Object.assign(this.state, change, { board: this.board.state(this.state.now), query: this.find.query, results: this.find.results(this.state.now), spot: spot?.state, isPhone: innerWidth <= PHONE })
    const next = document.createElement('div')
    next.innerHTML = page(this.state)
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-key')) key.textContent = 'Ctrl ↩'
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-mod')) key.textContent = 'Ctrl'
    this.motion.around(() => morph(this.root, next))
    this.focus()
    document.title = spot ? `${spot.title} · ${this.state.host}` : this.state.host
  }

  private async load(): Promise<void> {
    try {
      await this.board.load()
      const { spots } = this.board
      this.draw({ screen: spots.length ? 'spots' : this.remote.session ? 'waiting' : 'sign-in', error: undefined })
      const wanted = decodeURIComponent(location.hash.slice(2))
      if (wanted && spots.some(({ id }) => id === wanted)) await this.open(wanted)
    } catch (error) {
      this.draw({ screen: this.remote.session ? 'waiting' : 'sign-in', error: messageOf(error) })
    }
  }

  private async signIn(name?: string): Promise<void> {
    if (this.state.isBusy) return
    this.draw({ isBusy: true, error: undefined })
    try {
      const session = await Session.open(passkeys, name)
      this.remote.signIn(session)
      if (name !== undefined) localStorage.setItem(NAME, name)
      this.leave()
      this.kept.forget()
      this.find.type('')
      this.draw({ npub: npub(session.key.pubkey), name: name ?? this.state.name })
      await this.load()
    } catch (error) {
      this.draw({ error: messageOf(error) })
    } finally {
      this.draw({ isBusy: false })
    }
  }

  /** Keeps the focus in the search while nothing lies over the board, and else on a row or a button of the open spot, so a person can type and step at any time. */
  private focus(): void {
    const active = document.activeElement
    if (!HAS_MOUSE || (active !== document.body && active?.isConnected)) return
    if (this.isOnBoard) this.search?.focus({ preventScroll: true })
    else if (this.isOnSheet) this.stops.rest(this.spot?.chosen)
  }

  private get search(): HTMLInputElement | null {
    return this.root.querySelector('.w-find')
  }

  private partOf(key?: string): HTMLElement | null {
    return key === undefined ? null : this.root.querySelector(`[data-key="${CSS.escape(key)}"]`)
  }

  /** Opens the spot `id` out of the part of the page with the key `origin`, on its first sheet or by `press`. */
  private async open(id: string, origin = `card:${id}`, press?: Press): Promise<void> {
    history.replaceState(null, '', `#/${encodeURIComponent(id)}`)
    this.leave()
    const spot = this.board.spots.find((each) => each.id === id)
    if (!spot) return
    if (origin.startsWith('card:')) this.board.choose(id)
    else this.find.choose(origin)
    ;(document.activeElement as HTMLElement | null)?.blur()
    const opened = new OpenSpot(this, spot)
    this.spot = opened
    this.state.origin = origin
    await (press ? opened.enter(press) : opened.open())
    if (this.spot === opened && !opened.isOpen) this.close()
  }

  grows(): void {
    this.motion.grow(this.partOf(this.state.origin))
  }

  acted(id: string): void {
    this.find.refresh()
    void this.board.ask(id)
  }

  /** Puts the open spot back into its card, which then says what is new. */
  private async shut(): Promise<void> {
    const { spot } = this
    if (!spot || this.state.isShutting) return
    this.draw({ isShutting: true })
    await this.motion.shrink(this.partOf(this.state.origin))
    if (this.spot !== spot) return
    this.close()
    void this.board.ask(spot.id)
  }

  private leave(): void {
    this.spot?.close()
    this.spot = undefined
    this.state.isShutting = false
  }

  /** Opens the menu of `lines` under `from`, with the focus on its first. */
  private openMenu(from: HTMLElement, lines: MenuLine[]): void {
    this.draw({ menu: menuUnder(from, lines) })
    this.root.querySelector<HTMLElement>('.w-menu button')?.focus()
  }

  /** Opens the menu of the open spot, or of its item `name`. */
  private openSpotMenu(from: HTMLElement, name?: string): void {
    const { spot } = this
    if (spot) this.openMenu(from, spot.menu(name === undefined ? undefined : spot.frame.find(name)))
  }

  /** Opens the menu of the item `name` that a search found in the spot `id`. */
  private openFoundMenu(from: HTMLElement, id: string, name: string): void {
    const found = this.find.found(id, name)
    if (!found) return
    const { frame, block } = found
    this.openMenu(from, menuOf(frame, this.remote.tomls.get(id), (press) => void this.open(id, `found:${id}:${name}`, press), { item: block, isRoot: false }))
  }

  /** Opens the menu of the spot `id` from its card, `from`: Open, then its actions. */
  private async openCardMenu(from: HTMLElement, id: string): Promise<void> {
    const origin = from.dataset.key
    const toml = this.remote.tomls.get(id) ?? (await this.remote.toml(id).catch(() => undefined))
    if (!this.isOnBoard) return
    const actions = menuOf(this.board.faceOf(id).frame ?? new Frame(''), toml, (press) => void this.open(id, origin, press), { isRoot: true })
    this.openMenu(from, [{ label: 'Open', run: () => void this.open(id, origin) }, ...actions])
  }

  private openFound(id: string, name: string): void {
    const block = this.find.found(id, name)?.block
    if (block) void this.open(id, `found:${id}:${name}`, { block, item: block, fallback: 'press' })
  }

  /** The card or the result that the arrows are on. */
  private get chosen(): HTMLElement | null {
    const { results, board } = this.state
    return this.isOnBoard ? this.partOf(results ? results.chosen : board?.chosen && `card:${board.chosen}`) : null
  }

  /** Opens the menu of what is chosen: a card, a result, or a row of the open spot, else of that spot. */
  private actions(): void {
    const { chosen } = this
    const row = this.spot ? document.activeElement?.closest('.w-row') : chosen
    const more = row?.querySelector<HTMLElement>('.w-more') ?? (this.spot ? this.root.querySelector<HTMLElement>('.w-sheet [data-act="actions"]') : null)
    const id = chosen?.querySelector<HTMLElement>('[data-open]')?.dataset.open
    if (more) more.click()
    else if (chosen && id) void this.openCardMenu(chosen, id)
  }

  /** Opens what is chosen; while a person types, only once the results are those of the text. */
  private openChosen(): boolean {
    if (!this.chosen || this.board.isArranging || !this.find.isSettled) return false
    this.chosen.querySelector<HTMLElement>('.w-face')?.click()
    return true
  }

  /** Brings the person to the search of the board, or of the sheet in front; whether it has one. */
  private toSearch(): boolean {
    const search = this.isOnBoard ? this.search : this.isOnSheet ? this.root.querySelector<HTMLElement>('.w-search') : null
    search?.focus()
    return search !== null
  }

  private close(screen = this.state.screen): void {
    history.replaceState(null, '', location.pathname)
    this.leave()
    this.draw({ screen })
  }

  private edit(): void {
    this.board.isEditing = !this.board.isEditing
    this.draw()
  }

  /** Leaves what is in front: a held card, the menu, a sheet, the open spot, or the edit of the board. */
  private escape(): void {
    if (this.hand.cancel()) return
    if (this.state.menu) {
      ;(document.activeElement as HTMLElement | null)?.blur()
      this.draw({ menu: undefined })
    }
    else if (this.state.isShowingKeys) this.draw({ isShowingKeys: false })
    else if (this.spot?.isDeep) this.spot.back()
    else if (this.spot) void this.shut()
    else if (this.find.query) this.find.type('')
    else if (this.board.isEditing) this.edit()
  }

  /** Steps from the chosen card, result, row or button to the next, or moves the card there while `isMove`. */
  private step(dx: number, dy: number, isMove: boolean): boolean {
    if (this.isOnSheet) return this.stops.step(dx, dy)
    if (!this.isOnBoard) return false
    if (!this.state.results) this.board.step(dx, dy, isMove)
    else if (dy) this.find.step(dy)
    this.chosen?.scrollIntoView({ block: 'nearest' })
    return true
  }

  /** Arranges the board while its key is down. */
  private arrange(isKeyDown: boolean): void {
    if (this.board.isKeyDown === isKeyDown || (isKeyDown && (!this.isOnBoard || this.state.results))) return
    this.board.isKeyDown = isKeyDown
    this.draw()
  }

  /** Sends the form that is shown, or else presses the main button of the open spot. */
  private confirm(): void {
    const form = this.root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    else if (this.spot) this.spot.confirm()
    else this.openChosen()
  }

  /** Selects the `at`th button of the open spot, but not under a menu. */
  private choose(at: number): void {
    if (this.isOnSheet) this.stops.select(at)
  }

  private listen(): void {
    this.hand.listen()
    this.root.addEventListener('click', (event) => {
      const from = event.target instanceof Element ? event.target : undefined
      const at = (name: string) => from?.closest<HTMLElement>(`[data-${name}]`)
      const [act, open, more, entry, press, hide, show, whole] = ['act', 'open', 'more', 'entry', 'press', 'hide', 'show', 'whole'].map(at)
      const found = at('found')?.dataset.found
      if (this.state.menu && !from?.closest('.w-menu')) this.draw({ menu: undefined })
      if (entry) this.state.menu?.lines[Number(entry.dataset.entry)]?.run()
      else if (act && act.tagName !== 'FORM') this.acts[act.dataset.act ?? '']?.(act)
      else if (hide) this.board.hide(hide.dataset.hide ?? '')
      else if (show) this.board.show(show.dataset.show ?? '')
      else if (whole) this.find.showAll(whole.dataset.whole ?? '')
      else if (open) void this.open(open.dataset.open ?? '', open.closest<HTMLElement>('[data-key]')?.dataset.key)
      else if (more && found !== undefined) this.openFoundMenu(more, found, more.dataset.more ?? '')
      else if (more) this.openSpotMenu(more, more.dataset.more)
      else if (press && found !== undefined) this.openFound(found, press.dataset.press ?? '')
      else if (press) this.spot?.pressed(press.dataset.press ?? '')
    })
    this.root.addEventListener('focusin', ({ target }) => (target as HTMLElement).closest('.w-sheet') && this.spot?.chose(nameOf(target as HTMLElement)))
    this.root.addEventListener('submit', (event) => {
      event.preventDefault()
      const form = event.target as HTMLFormElement
      if (form.dataset.act === 'join') void this.signIn(form.querySelector<HTMLInputElement>('[data-name]')?.value.trim() || 'Me')
      else void this.spot?.submit(form)
    })
    this.root.addEventListener('input', (event) => {
      const control = event.target as HTMLInputElement
      if (control.dataset.name !== undefined) this.state.name = control.value
      if (control.dataset.find !== undefined) {
        this.board.isEditing = false
        return this.find.type(control.value)
      }
      if (control.dataset.search === undefined && control.dataset.field === undefined) return
      if (control.closest('form')) return this.spot?.changed(control)
      clearTimeout(this.typing)
      const isTyped = control.matches('.w-text')
      const run = () => (control.dataset.search === undefined ? this.spot?.changed(control) : void this.spot?.search(control.value))
      if (isTyped) this.typing = setTimeout(run, control.dataset.search === undefined ? TYPING : 0)
      else if (control.type !== 'range') run()
    })
    this.root.addEventListener('change', (event) => {
      const control = event.target as HTMLInputElement
      if (control.type === 'range' && !control.closest('form')) this.spot?.changed(control)
    })
    new Keyboard(this.root, IS_MAC ? 'Meta' : 'Control', { confirm: () => this.confirm(), leave: () => this.escape(), step: (dx, dy, isMove) => this.step(dx, dy, isMove), open: () => this.openChosen(), arrange: (isOn) => this.arrange(isOn), undo: () => !this.spot && this.board.undo(), find: () => this.toSearch(), actions: () => this.actions(), choose: (at) => this.choose(at), turn: (by) => this.isOnSheet && this.spot?.turn(by), help: () => this.draw({ isShowingKeys: true }) }).listen()
    addEventListener('resize', () => this.draw())
    addEventListener('visibilitychange', () => {
      if (document.visibilityState !== 'visible' || this.state.screen !== 'spots') return
      this.spot?.refresh()
      this.board.refresh()
    })
  }
}

const root = document.getElementById('page')
if (root) void new Page(root).start()
