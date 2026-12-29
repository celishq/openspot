import type { Block } from '../../frame/blocks.ts'
import { npub } from '../../nostr/key.ts'
import { RemoteSpots } from '../remote-spots.ts'
import { Session } from '../session.ts'
import { page, type State } from '../view.ts'
import { Fields } from './fields.ts'
import { Hand } from './hand.ts'
import { KeptSheets } from './kept-sheets.ts'
import { Keyboard } from './keyboard.ts'
import { LiveBoard } from './live-board.ts'
import { messageOf } from './message.ts'
import { morph } from './morph.ts'
import { grow, Places } from './motion.ts'
import { OpenSpot, type Surroundings } from './open-spot.ts'
import { passkeys } from './passkeys.ts'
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
  private readonly hand: Hand
  private spot?: OpenSpot
  private presses: (() => void)[] = []
  private typing?: ReturnType<typeof setTimeout>
  private readonly state: State = { host: location.host, screen: 'loading', sheets: [], hasActions: false, searches: false, isBusy: false, name: localStorage.getItem(NAME) ?? '', now: Date.now() }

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
    Object.assign(this.state, change, { board: this.board.state(this.state.now), spot: spot && { id: spot.id, title: spot.title, icon: spot.icon }, sheets: spot?.sheets ?? [], hasActions: spot !== undefined && spot.entries().length > 0, searches: spot?.searches === true })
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
      this.draw({ npub: npub(this.remote.session.key.pubkey), name: name ?? this.state.name })
      await this.load()
    } catch (error) {
      this.draw({ error: messageOf(error) })
    } finally {
      this.draw({ isBusy: false })
    }
  }

  private async open(id: string): Promise<void> {
    history.replaceState(null, '', `#/${encodeURIComponent(id)}`)
    this.leave()
    const spot = this.board.spots.find((each) => each.id === id)
    if (!spot) return
    this.spot = new OpenSpot(this, spot)
    await this.spot.open()
  }

  grows(): void {
    if (this.spot) void grow(this.root.querySelector('.w-sheet'), this.cardOf(this.spot.id))
  }

  acted(id: string): void {
    void this.board.ask(id)
  }

  private cardOf(id: string): HTMLElement | null {
    return this.root.querySelector(`[data-card="${CSS.escape(id)}"]`)
  }

  /** Puts the open spot back into its card, which then says what is new. */
  private async shut(): Promise<void> {
    const { spot } = this
    if (!spot) return
    await grow(this.root.querySelector('.w-sheet'), this.cardOf(spot.id), true)
    if (this.spot !== spot) return
    this.close()
    this.cardOf(spot.id)?.querySelector<HTMLElement>('.w-face')?.focus()
    void this.board.ask(spot.id)
  }

  private leave(): void {
    this.spot?.close()
    this.spot = undefined
  }

  private openMenu(from: Element, item?: Block): void {
    const all = this.spot?.entries(item) ?? []
    this.presses = all.map(({ press }) => () => void this.spot?.press(press))
    const { right, bottom } = from.getBoundingClientRect()
    const top = Math.max(8, Math.min(bottom + 4, innerHeight - all.length * 32 - 20))
    this.draw({ menu: { entries: all.map(({ entry }) => entry), right: innerWidth - right, top } })
    this.root.querySelector<HTMLElement>('.w-menu button')?.focus()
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
    else if (act === 'actions') this.openMenu(from)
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
    if (this.state.menu) this.draw({ menu: undefined })
    else if (this.state.sheets.length > 1) this.spot?.back()
    else if (this.spot) void this.shut()
    else if (this.board.isEditing) this.edit()
  }

  /** Steps from the card that has the focus to the one beside it, or moves it there while `isMove`. */
  private step(dx: number, dy: number, isMove: boolean): boolean {
    if (this.spot || this.state.screen !== 'spots' || document.activeElement?.closest('.w-edit')) return false
    const id = document.activeElement?.closest<HTMLElement>('[data-card]')?.dataset.card
    if (isMove && id && this.board.isArranging) this.board.step(id, dx, dy)
    const next = id === undefined ? this.board.placed[0]?.id : isMove ? id : this.board.beside(id, dx, dy)
    if (next) this.cardOf(next)?.querySelector<HTMLElement>('.w-face')?.focus()
    return true
  }

  /** Arranges the board while its key is down. */
  private arrange(isKeyDown: boolean): void {
    if (this.board.isKeyDown === isKeyDown || (isKeyDown && (this.spot || this.state.screen !== 'spots'))) return
    this.board.isKeyDown = isKeyDown
    this.draw()
  }

  /** Sends the form that is shown, or else presses the main button of the open spot. */
  private confirm(): void {
    const form = this.root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    else this.spot?.confirm()
  }

  private listen(): void {
    this.hand.listen()
    this.root.addEventListener('click', (event) => {
      const from = event.target instanceof Element ? event.target : undefined
      const at = (name: string) => from?.closest<HTMLElement>(`[data-${name}]`)
      const [act, open, more, entry, press, hide, show] = ['act', 'open', 'more', 'entry', 'press', 'hide', 'show'].map(at)
      if (this.state.menu && !from?.closest('.w-menu')) this.draw({ menu: undefined })
      if (entry) this.presses[Number(entry.dataset.entry)]?.()
      else if (act && act.tagName !== 'FORM') this.do(act.dataset.act ?? '', act)
      else if (hide) this.board.hide(hide.dataset.hide ?? '')
      else if (show) this.board.show(show.dataset.show ?? '')
      else if (open) void this.open(open.dataset.open ?? '')
      else if (more) this.openMenu(more, this.spot?.frame.find(more.dataset.more ?? ''))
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
    new Keyboard(this.root, IS_MAC ? 'Meta' : 'Control', { confirm: () => this.confirm(), leave: () => this.escape(), step: (dx, dy, isMove) => this.step(dx, dy, isMove), arrange: (isOn) => this.arrange(isOn), undo: () => !this.spot && this.board.undo() }).listen()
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
