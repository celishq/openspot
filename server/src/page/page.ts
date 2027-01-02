import { npub } from '../nostr/key.ts'
import { Acts } from './acts/acts.ts'
import { Board } from './board/board.ts'
import { Motion } from './motion/motion.ts'
import { patch } from './patch.ts'
import { setTimes } from './motion/spring.ts'
import { kept } from './kept.ts'
import { messageOf } from './message.ts'
import { RemoteSpots } from './remote-spots.ts'
import { Search } from './search/search.ts'
import { Account } from './own/account.ts'
import { EditBoard } from './own/edit-board.ts'
import { WallpaperCard } from './own/wallpaper-card.ts'
import { passkeys } from './sign-in/passkeys.ts'
import { Session } from './sign-in/session.ts'
import { PHONE, setSizes } from './sizes.ts'
import { Fields } from './spot/fields.ts'
import { KeptSheets } from './spot/kept-sheets.ts'
import { OpenSpot, type Surroundings } from './spot/open-spot.ts'
import type { Side } from './board/view.ts'
import type { Press } from './spot/press.ts'
import { Toasts } from './toasts.ts'
import { page, type State } from './view.ts'
import { photoOf } from './wallpaper/own-photo.ts'
import type { Wallpaper } from './wallpaper/wallpaper.ts'
import { Wallpapers } from './wallpaper/wallpapers.ts'

/** Whether a person points here with a mouse, so a field in focus brings up no keyboard over the page. */
const HAS_MOUSE = matchMedia('(hover: hover)').matches

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgent)

const NAME = 'openspot.name'

/** The page of a server in a browser: the sign-in, the spots a person may run, and the one that is open. */
export class Page implements Surroundings {
  readonly root: HTMLElement
  readonly motion: Motion
  readonly fields: Fields
  readonly toasts = new Toasts((toast) => this.draw({ toast }))
  readonly remote = new RemoteSpots(location.origin, [
    new EditBoard(() => this.toggle('edit')),
    new WallpaperCard(() => this.toggle('wallpapers')),
    new Account(() => ({ ...this.state, member: this.remote.member }), { signIn: () => this.close('sign-in'), signOut: () => location.replace(location.pathname), copy: (text) => this.copy(text) }),
  ])
  readonly kept = new KeptSheets()
  readonly board = new Board(this.remote, () => this.draw(), () => this.drawSoon())
  readonly find = new Search(this.remote, this.board, () => this.draw(), () => this.drawSoon())
  private readonly acts: Acts
  /** Whether something waits to be drawn, and whether the sheet that comes has something new to show once it is there. */
  private isDue = false
  private isLate = false
  private papered?: Wallpaper
  spot?: OpenSpot
  readonly state: State = { host: location.host, wallpapers: new Wallpapers(), screen: 'loading', query: '', isShutting: false, isPhone: false, isBusy: false, name: kept.read(NAME) ?? '', now: Date.now() }

  constructor(root: HTMLElement) {
    this.root = root
    this.motion = new Motion(root)
    this.fields = new Fields(root)
    this.acts = new Acts(this)
  }

  async start(): Promise<void> {
    setTimes(document.documentElement.style)
    setSizes(document.documentElement.style)
    this.acts.listen(IS_MAC ? 'Meta' : 'Control')
    addEventListener('resize', () => this.draw())
    addEventListener('visibilitychange', () => this.refresh())
    await this.load()
    setInterval(() => {
      if (!this.spot?.frame.countsDown && !this.board.cards.countsDown) return
      this.state.now = Date.now()
      this.draw()
    }, 1000)
  }

  get isBusy(): boolean {
    return this.state.isBusy
  }

  /** Whether nothing lies over the board or its results, but a spot that goes back into its card. */
  get isOnBoard(): boolean {
    return this.state.screen === 'spots' && (!this.spot || this.state.isShutting) && !this.state.menu && !this.state.over
  }

  /** Whether a sheet is in front, with nothing over it. */
  get isOnSheet(): boolean {
    return this.spot?.isOpen === true && !this.state.menu && !this.state.over && !this.state.isShutting
  }

  draw(change: Partial<State> = {}): void {
    const { spot } = this
    this.isDue = false
    Object.assign(this.state, change, { board: this.board.state(this.state.now), query: this.find.query, member: this.remote.member, results: this.find.results(this.state.now), spot: spot?.state, isPhone: innerWidth <= PHONE })
    this.root.classList.toggle('w-phone', this.state.isPhone)
    this.paper()
    const next = document.createElement('div')
    next.innerHTML = page(this.state)
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-key')) key.textContent = 'Ctrl ↩'
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-mod')) key.textContent = 'Ctrl'
    const { menu } = this.state
    if (menu?.row !== undefined) next.querySelector(`.w-body [data-press="${CSS.escape(menu.row)}"]`)?.closest('.w-row')?.classList.add('w-marked')
    this.holdSheet(next)
    this.motion.moveCards(() => patch(this.root, next))
    this.focus()
    this.reach()
    document.title = spot ? `${spot.title} · ${this.state.host}` : this.state.host
  }

  /** Asks for the next rows of the open sheet once it is in its place and less than its own height of them is left to scroll. */
  reach(): void {
    if (!this.isOnSheet || !this.spot?.sheets.hasMore) return
    if (this.motion.coming) {
      void this.motion.rests().then(() => this.reach())
      return
    }
    const body = this.root.querySelector('.w-sheet .w-body')
    if (body && body.scrollHeight - body.scrollTop < 2 * body.clientHeight) void this.spot.sheets.more()
  }

  /** Keeps what the sheet that comes shows in `next`, and draws again once it is there: a change of what it holds would stop it on its way. */
  private holdSheet(next: Element): void {
    const { coming } = this.motion
    const sheet = coming && next.querySelector(`[data-key="${coming.dataset.key}"]`)
    if (!coming || !sheet || sheet.isEqualNode(coming)) return
    sheet.replaceWith(coming.cloneNode(true))
    if (this.isLate) return
    this.isLate = true
    void this.motion.rests().then(() => {
      this.isLate = false
      this.draw()
    })
  }

  /** Draws once for all that asks for it before the next frame of the screen. */
  drawSoon(): void {
    if (this.isDue) return
    this.isDue = true
    requestAnimationFrame(() => this.isDue && this.draw())
  }

  async load(): Promise<void> {
    try {
      await this.board.load()
      const { spots, isEmpty } = this.board
      this.draw({ screen: !isEmpty ? 'spots' : this.remote.session ? 'waiting' : 'sign-in', error: undefined })
      const wanted = decodeURIComponent(location.hash.slice(2))
      if (wanted && spots.some(({ id }) => id === wanted)) await this.open(wanted)
    } catch (error) {
      this.draw({ screen: this.remote.session ? 'waiting' : 'sign-in', error: messageOf(error) })
    }
  }

  /** Looks again whether the person was added, and says when they weren't. */
  async again(): Promise<void> {
    await this.load()
    if (this.state.screen === 'waiting' && !this.state.error) this.toasts.show({ words: 'Not added yet.' })
  }

  async signIn(name?: string): Promise<void> {
    if (this.state.isBusy) return
    this.draw({ isBusy: true, error: undefined })
    try {
      const session = await Session.open(passkeys, name)
      this.remote.signIn(session)
      if (name !== undefined) kept.write(NAME, name)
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
    if (this.state.screen === 'join' && document.activeElement === document.body) this.root.querySelector<HTMLElement>('[data-name]')?.focus()
    const active = document.activeElement
    if (!HAS_MOUSE || (active !== document.body && active?.isConnected)) return
    if (this.isOnBoard) this.root.querySelector<HTMLElement>('.w-find')?.focus({ preventScroll: true })
    else if (this.isOnSheet) this.acts.rest()
  }

  private partOf(key?: string): HTMLElement | null {
    return key === undefined ? null : this.root.querySelector(`[data-key="${CSS.escape(key)}"]`)
  }

  /** Opens the spot `id` out of the part of the page with the key `origin`, on its first sheet or by `press`; one that is on its way back there turns round. */
  async open(id: string, origin = `card:${id}`, press?: Press): Promise<void> {
    if (!press && this.state.isShutting && this.spot?.id === id && this.state.origin === origin && this.motion.regrow()) {
      this.draw({ isShutting: false })
      return
    }
    if (this.remote.press(id)) return
    this.board.side = undefined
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
    void this.board.cards.ask(id)
  }

  /** Asks for what the page shows again when a person comes back to it. */
  private refresh(): void {
    if (document.visibilityState !== 'visible' || this.state.screen !== 'spots') return
    this.spot?.sheets.refresh()
    this.board.refresh()
  }

  /** Puts the open spot back into its card, which then says what is new, unless the person opens it again on the way. */
  async shut(): Promise<void> {
    const { spot } = this
    if (!spot || this.state.isShutting) return
    ;(document.activeElement as HTMLElement | null)?.blur()
    this.draw({ isShutting: true })
    if (!(await this.motion.shrink(this.partOf(this.state.origin))) || this.spot !== spot) return
    this.close()
    void this.board.cards.ask(spot.id)
  }

  private leave(): void {
    this.spot?.close()
    this.spot = undefined
    this.state.isShutting = false
  }

  /** The card or the result that the arrows are on. */
  get chosen(): HTMLElement | null {
    const { results, board } = this.state
    return this.isOnBoard ? this.partOf(results ? results.chosen : board?.chosen && `card:${board.chosen}`) : null
  }

  close(screen = this.state.screen): void {
    history.replaceState(null, '', location.pathname)
    this.leave()
    this.draw({ screen })
  }

  /** Shows the list `side` beside the board, or takes it away. */
  toggle(side: Side): void {
    const { board } = this
    board.side = board.side === side ? undefined : side
    if (board.side) this.find.type('')
    this.draw()
  }

  /** Puts the chosen wallpaper under the page. */
  private paper(): void {
    const { chosen } = this.state.wallpapers
    if (chosen === this.papered) return
    this.papered = chosen
    document.documentElement.classList.toggle('w-walled', chosen !== undefined)
    document.body.style.background = chosen?.background ?? ''
  }

  /** Puts the person's own photo `file` under the page, and says when it can't be read or kept. */
  async addPhoto(file: File): Promise<void> {
    try {
      const isKept = this.state.wallpapers.addPhoto(await photoOf(file))
      if (!isKept) this.toasts.show({ words: 'This browser has no room to keep your photo, so it stays only until you close the page.', isBad: true })
    } catch (error) {
      this.toasts.show({ words: messageOf(error), isBad: true })
    }
    this.draw()
  }

  /** Puts `text` in the clipboard, and says so. */
  copy(text: string): void {
    void navigator.clipboard.writeText(text).then(() => this.toasts.show({ words: 'Copied.' }), () => this.toasts.show({ words: 'Select the line and copy it.', isBad: true }))
  }
}

const root = document.getElementById('page')
if (root) void new Page(root).start()
