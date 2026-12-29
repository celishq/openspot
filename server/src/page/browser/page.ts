import { type Block, id as idOf, labelOf } from '../../frame/blocks.ts'
import { readFrame } from '../../frame/tree.ts'
import { npub } from '../../nostr/key.ts'
import { RemoteSpots } from '../remote-spots.ts'
import { Session } from '../session.ts'
import { page, type State } from '../view.ts'
import { Fields } from './fields.ts'
import { Keyboard } from './keyboard.ts'
import { messageOf } from './message.ts'
import { morph } from './morph.ts'
import { Places } from './motion.ts'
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
  private spot?: OpenSpot
  private presses: (() => void)[] = []
  private typing?: ReturnType<typeof setTimeout>
  private readonly state: State = { host: location.host, screen: 'loading', sheets: [], hasActions: false, searches: false, isBusy: false, name: localStorage.getItem(NAME) ?? '', now: Date.now() }

  constructor(root: HTMLElement) {
    this.root = root
    this.fields = new Fields(root)
  }

  async start(): Promise<void> {
    this.listen()
    await this.load()
    setInterval(() => {
      if (!this.spot?.frame.countsDown) return
      this.state.now = Date.now()
      this.draw()
    }, 1000)
  }

  get isBusy(): boolean {
    return this.state.isBusy
  }

  draw(change: Partial<State> = {}): void {
    const { spot } = this
    Object.assign(this.state, change, { spot: spot?.id, title: spot?.title, sheets: spot?.sheets ?? [], hasActions: spot !== undefined && spot.entries().length > 0, searches: spot?.searches === true })
    const next = document.createElement('div')
    next.innerHTML = page(this.state)
    if (!IS_MAC) for (const key of next.querySelectorAll('.w-key')) key.textContent = 'Ctrl ↩'
    const places = new Places(this.root)
    morph(this.root, next)
    places.settle()
    document.title = this.state.title ? `${this.state.title} · ${this.state.host}` : this.state.host
  }

  private async load(): Promise<void> {
    try {
      const { rows } = readFrame(await this.remote.list())
      const isKnown = this.remote.session !== undefined
      this.draw({ spots: rows.map((row) => row.block), screen: rows.length ? 'spots' : isKnown ? 'waiting' : 'sign-in', error: undefined })
      const wanted = decodeURIComponent(location.hash.slice(2))
      if (wanted && rows.some((row) => idOf(row.block) === wanted)) await this.open(wanted)
    } catch (error) {
      this.draw({ spots: [], screen: this.remote.session ? 'waiting' : 'sign-in', error: messageOf(error) })
    }
  }

  private async signIn(name?: string): Promise<void> {
    if (this.state.isBusy) return
    this.draw({ isBusy: true, error: undefined })
    try {
      this.remote.session = await Session.open(passkeys, name)
      if (name !== undefined) localStorage.setItem(NAME, name)
      this.leave()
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
    const block = this.state.spots?.find((each) => idOf(each) === id)
    this.spot = new OpenSpot(this, id, block && labelOf(block))
    await this.spot.open()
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
    else if (act === 'spots') this.close()
    else if (act === 'actions') this.openMenu(from)
  }

  private close(screen = this.state.screen): void {
    history.replaceState(null, '', location.pathname)
    this.leave()
    this.draw({ screen })
  }

  /** Sends the form that is shown, or else presses the main button of the open spot. */
  private confirm(): void {
    const form = this.root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    else this.spot?.confirm()
  }

  private listen(): void {
    this.root.addEventListener('click', (event) => {
      const from = event.target instanceof Element ? event.target : undefined
      const at = (name: string) => from?.closest<HTMLElement>(`[data-${name}]`)
      const [act, open, more, entry, press] = ['act', 'open', 'more', 'entry', 'press'].map(at)
      if (this.state.menu && !from?.closest('.w-menu')) this.draw({ menu: undefined })
      if (entry) this.presses[Number(entry.dataset.entry)]?.()
      else if (act && act.tagName !== 'FORM') this.do(act.dataset.act ?? '', act)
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
    new Keyboard(this.root, { confirm: () => this.confirm(), leave: () => (this.state.menu ? this.draw({ menu: undefined }) : this.spot?.back()) }).listen()
    addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible') this.spot?.refresh()
    })
  }
}

const root = document.getElementById('page')
if (root) void new Page(root).start()
