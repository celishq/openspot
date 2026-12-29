import { Frame } from '../../frame/frame.ts'
import { npub } from '../../nostr/key.ts'
import { RemoteSpots } from '../remote-spots.ts'
import { Session } from '../session.ts'
import { SpotToml } from '../../spots/spot-toml.ts'
import { type Entry, page, type State } from '../view.ts'
import { Fields } from './fields.ts'
import { Hand } from './hand.ts'
import { KeptSheets } from './kept-sheets.ts'
import { Keyboard } from './keyboard.ts'
import { LiveBoard } from './live-board.ts'
import { LiveSearch } from './live-search.ts'
import { messageOf } from './message.ts'
import { morph } from './morph.ts'
import { grow, Places } from './motion.ts'
import { OpenSpot, type Surroundings } from './open-spot.ts'
import { passkeys } from './passkeys.ts'
import { entriesOf, type Press } from './press.ts'
import { Toasts } from './toasts.ts'

/** How long a person stops typing before the page runs it, in milliseconds. */
const TYPING = 300

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgent)

const NAME = 'openspot.name'

/** The page of a server in a browser: the sign-in, the spots a person may run, and the one that is open. */
class Page implements Surroundings {
  readonly root: HTMLElement
  readonly fields: Fields
  readonly toasts = new Toasts((toast) => this.draw({ toast }))
  readonly remote = new RemoteSpots(location.origin)
  readonly kept = new KeptSheets()
  private readonly board = new LiveBoard(this.remote, () => this.draw())
  private readonly find = new LiveSearch(this.remote, () => this.board.spots, () => this.draw())
  private readonly hand: Hand
  private spot?: OpenSpot
  /** The card or the row that the open spot came out of. */
  private origin: () => HTMLElement | null = () => null
  private opener?: HTMLElement
  private presses: (() => void)[] = []
  private typing?: ReturnType<typeof setTimeout>
  private readonly state: State = { host: location.host, screen: 'loading', query: '', isShowingKeys: false, sheets: [], hasActions: false, searches: false, isBusy: false, name: localStorage.getItem(NAME) ?? '', now: Date.now() }

  constructor(root: HTMLElement) {
    this.root = root
    this.fields = new Fields(root)
    this.hand = new Hand(root, this.board, () => this.draw())
  }

  async start(): Promise<void> {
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

  draw(change: Partial<State> = {}): void {
    const { spot } = this
    Object.assign(this.state, change, { board: this.board.state(this.state.now), query: this.find.query, results: this.find.results, spot: spot && { id: spot.id, title: spot.title, icon: spot.icon }, sheets: spot?.sheets ?? [], hasActions: spot !== undefined && spot.entries().length > 0, searches: spot?.searches === true })
    const next = document.createElement('div')
    next.innerHTML = page(this.state)
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-key')) key.textContent = 'Ctrl ↩'
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-mod')) key.textContent = 'Ctrl'
    const places = new Places(this.root)
    morph(this.root, next)
    places.settle()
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
      this.remote.session = await Session.open(passkeys, name)
      if (name !== undefined) localStorage.setItem(NAME, name)
      this.leave()
      this.kept.clear()
      this.find.type('')
      this.draw({ npub: npub(this.remote.session.key.pubkey), name: name ?? this.state.name })
      await this.load()
    } catch (error) {
      this.draw({ error: messageOf(error) })
    } finally {
      this.draw({ isBusy: false })
    }
  }

  /** Opens the spot `id` out of `origin`, on its first sheet or by `press`. */
  private async open(id: string, origin = () => this.cardOf(id), press?: Press): Promise<void> {
    history.replaceState(null, '', `#/${encodeURIComponent(id)}`)
    this.leave()
    const spot = this.board.spots.find((each) => each.id === id)
    if (!spot) return
    this.root.querySelector<HTMLElement>('.w-find:focus')?.blur()
    this.origin = origin
    const opened = new OpenSpot(this, spot)
    this.spot = opened
    await (press ? opened.enter(press) : opened.open())
    if (this.spot === opened && !opened.sheets.length) this.close()
  }

  grows(): void {
    if (this.spot) void grow(this.root.querySelector('.w-sheet'), this.origin())
  }

  acted(id: string): void {
    this.find.refresh()
    void this.board.ask(id)
  }

  private cardOf(id: string): HTMLElement | null {
    return this.root.querySelector(`[data-card="${CSS.escape(id)}"]`)
  }

  /** Puts the open spot back into its card, which then says what is new. */
  private async shut(): Promise<void> {
    const { spot } = this
    if (!spot) return
    await grow(this.root.querySelector('.w-sheet'), this.origin(), true)
    if (this.spot !== spot) return
    this.close()
    this.origin()?.querySelector<HTMLElement>('.w-face, .w-press')?.focus()
    void this.board.ask(spot.id)
  }

  private leave(): void {
    this.spot?.close()
    this.spot = undefined
  }

  private openMenu(from: HTMLElement, all: { entry: Entry; press: () => void }[]): void {
    this.opener = from
    this.presses = all.map(({ press }) => press)
    const { right, bottom } = from.getBoundingClientRect()
    const top = Math.max(8, Math.min(bottom + 4, innerHeight - all.length * 32 - 20))
    this.draw({ menu: { entries: all.map(({ entry }) => entry), right: innerWidth - right, top } })
    this.root.querySelector<HTMLElement>('.w-menu button')?.focus()
  }

  /** Opens the menu of the open spot, or of its item `name`. */
  private openSpotMenu(from: HTMLElement, name?: string): void {
    const { spot } = this
    if (spot) this.openMenu(from, spot.entries(name === undefined ? undefined : spot.frame.find(name)).map(({ entry, press }) => ({ entry, press: () => void spot.press(press) })))
  }

  /** Opens the menu of the item `name` that a search found in the spot `id`. */
  private openFoundMenu(from: HTMLElement, id: string, name: string): void {
    const found = this.find.found(id, name)
    if (!found) return
    const { frame, block } = found
    this.openMenu(from, entriesOf(frame, this.kept.tomls.get(id), { item: block, isRoot: false }).map(({ entry, press }) => ({ entry, press: () => void this.open(id, () => this.rowOf(id, name), press) })))
  }

  /** Opens the menu of the card of the spot `id`: Open, then its actions. */
  private async openCardMenu(id: string): Promise<void> {
    const toml = this.kept.tomls.get(id) ?? (await this.remote.toml(id).then((text) => new SpotToml(text), () => undefined))
    const card = this.cardOf(id)
    if (!card || this.spot || this.state.menu) return
    if (toml) this.kept.tomls.set(id, toml)
    const actions = entriesOf(this.board.frameOf(id) ?? new Frame(''), toml, { isRoot: true })
    this.openMenu(card, [{ entry: { label: 'Open', isBad: false }, press: () => void this.open(id) }, ...actions.map(({ entry, press }) => ({ entry, press: () => void this.open(id, undefined, press) }))])
  }

  private openFound(id: string, name: string): void {
    const block = this.find.found(id, name)?.block
    if (block) void this.open(id, () => this.rowOf(id, name), { block, item: block, fallback: 'press' })
  }

  private rowOf(id: string, name: string): HTMLElement | null {
    return this.root.querySelector(`[data-found="${CSS.escape(id)}"] [data-key="row:${CSS.escape(name)}"]`)
  }

  /** Opens the menu of the row or the card that has the focus, else of the open spot. */
  private actions(): void {
    const active = document.activeElement
    const row = active?.closest('.w-row') ?? (active?.matches('.w-find') ? this.root.querySelector('.w-found .w-row') : null)
    const more = row?.querySelector<HTMLElement>('.w-more') ?? (this.spot ? this.root.querySelector<HTMLElement>('.w-sheet [data-act="actions"]') : null)
    const card = active?.closest<HTMLElement>('[data-card]')?.dataset.card
    if (more) more.click()
    else if (card && !this.spot) void this.openCardMenu(card)
  }

  private toSearch(): boolean {
    if (this.spot || this.state.screen !== 'spots' || this.state.menu || this.state.isShowingKeys || this.board.isEditing) return false
    this.root.querySelector<HTMLInputElement>('.w-find')?.focus()
    return true
  }

  private do(act: string, from: HTMLElement): void {
    if (act === 'sign-in' || act === 'have') void this.signIn()
    else if (act === 'new') this.draw({ screen: 'join', error: undefined })
    else if (act === 'door') this.close('sign-in')
    else if (act === 'sign-out') location.replace(location.pathname)
    else if (act === 'again') void this.load()
    else if (act === 'copy') void navigator.clipboard.writeText(from.dataset.copy ?? '').then(() => this.toasts.show({ words: 'Copied.' }), () => this.toasts.show({ words: 'Select the line and copy it.', isBad: true }))
    else if (act === 'undo') this.toasts.undo()
    else if (act === 'back') this.spot?.back()
    else if (act === 'spots') void this.shut()
    else if (act === 'edit') this.edit()
    else if (act === 'undo-board') this.board.undo()
    else if (act === 'reset') this.board.reset()
    else if (act === 'actions') this.openSpotMenu(from)
    else if (act === 'keys') this.draw({ isShowingKeys: !this.state.isShowingKeys })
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
      this.draw({ menu: undefined })
      ;(this.opener?.matches('button') ? this.opener : this.opener?.querySelector<HTMLElement>('.w-face'))?.focus()
    } else if (this.state.isShowingKeys) this.draw({ isShowingKeys: false })
    else if (this.state.sheets.length > 1) this.spot?.back()
    else if (this.spot) void this.shut()
    else if (this.find.query) this.leaveSearch()
    else if (this.board.isEditing) this.edit()
  }

  private leaveSearch(): void {
    this.find.type('')
    this.root.querySelector<HTMLElement>('.w-find')?.blur()
  }

  /** Steps from the card that has the focus to the one beside it, or moves it there while `isMove`. */
  private step(dx: number, dy: number, isMove: boolean): boolean {
    if (this.spot || this.state.menu || this.state.results || this.state.screen !== 'spots' || document.activeElement?.closest('.w-edit')) return false
    const id = document.activeElement?.closest<HTMLElement>('[data-card]')?.dataset.card
    if (isMove && id && this.board.isArranging) this.board.step(id, dx, dy)
    const next = id === undefined ? this.board.placed[0]?.id : isMove ? id : this.board.beside(id, dx, dy)
    if (next) this.cardOf(next)?.querySelector<HTMLElement>('.w-face')?.focus()
    return true
  }

  /** Arranges the board while its key is down. */
  private arrange(isKeyDown: boolean): void {
    if (this.board.isKeyDown === isKeyDown || (isKeyDown && (this.spot || this.state.results || this.state.screen !== 'spots'))) return
    this.board.isKeyDown = isKeyDown
    this.draw()
  }

  /** Sends the form that is shown, or else presses the main button of the open spot. */
  private confirm(): void {
    const form = this.root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    else if (this.state.results && !this.spot && this.find.isSettled) this.root.querySelector<HTMLElement>('.w-found .w-press')?.click()
    else this.spot?.confirm()
  }

  /** Presses the `at`th button of the open spot, but not under a menu. */
  private choose(at: number): void {
    if (!this.state.menu && !this.state.isShowingKeys) this.root.querySelectorAll<HTMLElement>('.w-sheet .w-button')[at - 1]?.click()
  }

  private listen(): void {
    this.hand.listen()
    this.root.addEventListener('click', (event) => {
      const from = event.target instanceof Element ? event.target : undefined
      const at = (name: string) => from?.closest<HTMLElement>(`[data-${name}]`)
      const [act, open, more, entry, press, hide, show, whole] = ['act', 'open', 'more', 'entry', 'press', 'hide', 'show', 'whole'].map(at)
      const found = at('found')?.dataset.found
      if (this.state.menu && !from?.closest('.w-menu')) this.draw({ menu: undefined })
      if (entry) this.presses[Number(entry.dataset.entry)]?.()
      else if (act && act.tagName !== 'FORM') this.do(act.dataset.act ?? '', act)
      else if (hide) this.board.hide(hide.dataset.hide ?? '')
      else if (show) this.board.show(show.dataset.show ?? '')
      else if (whole) this.find.showAll(whole.dataset.whole ?? '')
      else if (open) void this.open(open.dataset.open ?? '', () => (open.isConnected ? open.parentElement : null))
      else if (more && found !== undefined) this.openFoundMenu(more, found, more.dataset.more ?? '')
      else if (more) this.openSpotMenu(more, more.dataset.more)
      else if (press && found !== undefined) this.openFound(found, press.dataset.press ?? '')
      else if (press) this.spot?.pressed(press.dataset.press ?? '')
    })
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
    new Keyboard(this.root, IS_MAC ? 'Meta' : 'Control', { confirm: () => this.confirm(), leave: () => this.escape(), step: (dx, dy, isMove) => this.step(dx, dy, isMove), arrange: (isOn) => this.arrange(isOn), undo: () => !this.spot && this.board.undo(), find: () => this.toSearch(), actions: () => this.actions(), choose: (at) => this.choose(at), help: () => this.draw({ isShowingKeys: true }) }).listen()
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
