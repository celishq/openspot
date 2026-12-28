import { type Block, id, labelOf, value, values } from '../../frame/blocks.ts'
import { readFrame } from '../../frame/tree.ts'
import { npub } from '../../nostr/key.ts'
import type { Answer } from '../../frame/answer.ts'
import { commandOf } from '../../frame/command.ts'
import { countsDown } from '../../frame/countdown.ts'
import { SpotToml } from '../../spots/spot-toml.ts'
import { actionsSheet, titled } from '../actions.ts'
import { type Inputs, RemoteSpots } from '../remote-spots.ts'
import { Session } from '../session.ts'
import { page, type Sheet, type State } from '../view.ts'
import { Fields } from './fields.ts'
import { Keyboard } from './keyboard.ts'
import { morph } from './morph.ts'
import { Places, shake, slide } from './motion.ts'
import { passkeys } from './passkeys.ts'
import { entriesOf, inputsOf, itemInputs, type Press } from './press.ts'
import { Stack } from './stack.ts'
import { Toasts } from './toasts.ts'

/** How long a person stops typing before the page runs it, and how old a sheet is when it's asked for again, in milliseconds. */
const TYPING = 300
const STALE = 5000
const LONG_LIST = 7

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgent)

const NAME = 'openspot.name'
const TEXT_EVENT = 'openspot.sheet.text'

const messageOf = (error: unknown) => (error instanceof Error ? error.message : String(error))

/** The page of a server in a browser: what it shows, and what each press of a person does. */
class Page {
  private readonly root: HTMLElement
  private readonly fields: Fields
  private readonly stack = new Stack()
  private readonly toasts = new Toasts((toast) => this.draw({ toast }))
  private readonly remote = new RemoteSpots(location.origin)
  private toml?: SpotToml
  private shownAt = 0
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
      if (!countsDown(this.sheet?.text ?? '')) return
      this.state.now = Date.now()
      this.draw()
    }, 1000)
  }

  private get sheet(): Sheet | undefined {
    return this.stack.shown
  }

  private draw(change: Partial<State> = {}): void {
    Object.assign(this.state, change, { sheets: this.stack.sheets })
    const text = this.sheet?.text ?? ''
    const items = readFrame(text).rows.length
    this.state.hasActions = entriesOf(text, this.toml, { isRoot: !this.sheet?.route }).length > 0
    this.state.searches = this.sheet !== undefined && (items > LONG_LIST || this.sheet.query !== '' || this.toml?.hears.includes(TEXT_EVENT) === true || /^variant=search$/m.test(text))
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
      if (wanted && rows.some((row) => id(row.block) === wanted)) await this.open(wanted)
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
      this.stack.clear()
      this.draw({ npub: npub(this.remote.session.key.pubkey), name: name ?? this.state.name, spot: undefined })
      await this.load()
    } catch (error) {
      this.draw({ error: messageOf(error) })
    } finally {
      this.draw({ isBusy: false })
    }
  }

  private async open(spot: string): Promise<void> {
    history.replaceState(null, '', `#/${encodeURIComponent(spot)}`)
    this.toml = undefined
    const block = this.state.spots?.find((each) => id(each) === spot)
    this.stack.clear()
    this.draw({ spot, title: block && labelOf(block), menu: undefined })
    const sheet = this.push({ route: '' })
    try {
      const toml = new SpotToml(await this.remote.toml(spot))
      if (this.sheet !== sheet) return
      this.toml = toml
      await this.show()
    } catch (error) {
      sheet.error = messageOf(error)
      this.draw()
    }
  }

  private push(given: Partial<Sheet> & { route: string }, replaces = false): Sheet {
    const sheet = this.stack.push(given, replaces)
    this.draw({ menu: undefined })
    if (this.stack.sheets.length > 1) slide(this.root.querySelector('.w-sheet'), false)
    return sheet
  }

  private pop(toRoot = false): void {
    if (!this.stack.pop(toRoot)) return
    this.draw({ menu: undefined })
    slide(this.root.querySelector('.w-sheet'), true)
  }

  /** Draws the shown sheet again from what `show` says now. */
  private async show(): Promise<void> {
    const { sheet, toml } = this
    const { spot } = this.state
    if (!sheet || !toml || spot === undefined) return
    const answer = await this.remote.call(spot, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': sheet.route, ...(sheet.query ? { 'openspot.query': sheet.query } : {}) })
    this.shownAt = Date.now()
    sheet.error = undefined
    if (answer.kind === 'error') {
      if (sheet.text !== undefined) this.toasts.show({ words: answer.text, isBad: true, link: answer.link })
      else sheet.error = answer.text
    } else if (answer.kind === 'nothing') sheet.text = !sheet.route && titled(toml).length ? actionsSheet(toml) : 'frame=\n'
    else sheet.text = answer.text
    this.draw()
  }

  private async press(press: Press): Promise<void> {
    const { block, item, fallback } = press
    const commands = values(block, 'action')
    const given = inputsOf(press)
    for (const text of commands.length ? commands : [fallback]) {
      const command = commandOf(text)
      if (command.does === 'nothing') return this.toasts.show({ words: `${labelOf(block)} works only in the Mac app.`, isBad: true })
      if (command.does === 'back') this.pop(command.toRoot)
      else if (command.does === 'push') {
        this.push({ route: command.route, title: command.title ?? labelOf(block), query: command.query ?? '' }, command.replaces)
        await this.show()
      } else if (!(await this.act(command.action, given, block, item))) return
    }
  }

  /** Runs an action, and shows what it answers; whether it was done. A press while another runs does nothing. */
  private async act(action: string, inputs: Inputs, block?: Block, item?: Block): Promise<boolean> {
    const { spot } = this.state
    const from = this.sheet
    if (this.state.isBusy || spot === undefined || !from) return false
    const declared = this.toml?.actions[action]
    const confirm = (block && value(block, 'confirm')) ?? declared?.confirm
    let isDone = false
    this.draw({ isBusy: true, waits: (block && value(block, 'wait')) ?? undefined, menu: undefined })
    try {
      if (confirm && !(await this.toasts.waits(confirm))) return false
      await this.remote.session?.confirm()
      const answer = await this.remote.call(spot, action, { ...inputs, ...(from.route ? { 'openspot.route': from.route } : {}) })
      isDone = answer.kind !== 'error'
      if (this.sheet !== from) return isDone
      return await this.take(answer, from, declared?.title ?? (block ? labelOf(block) : action), item)
    } catch (error) {
      this.toasts.show({ words: messageOf(error), isBad: true })
      return false
    } finally {
      if (!isDone) this.fields.restore()
      this.draw({ isBusy: false, waits: undefined })
    }
  }

  private async take(answer: Answer, from: Sheet, title: string, item?: Block): Promise<boolean> {
    const isForm = from.text?.startsWith('form=') === true
    if (answer.kind === 'error') {
      if (isForm) {
        from.error = answer.text
        this.draw()
        shake(this.root.querySelector('.w-form'))
      } else this.toasts.show({ words: answer.text, isBad: true, link: answer.link })
      return false
    }
    if (answer.kind === 'form') {
      if (isForm) Object.assign(from, { text: answer.text, typed: {}, error: undefined })
      else this.push({ route: from.route, title, text: answer.text, item })
      this.draw()
      this.root.querySelector<HTMLElement>('.w-form [data-field]')?.focus()
      return true
    }
    if (isForm) this.pop()
    if (answer.kind === 'frame') {
      const shown = this.sheet
      if (shown) shown.text = answer.text
      this.draw()
    } else await this.show()
    if (isForm && answer.kind !== 'frame') this.toasts.show({ words: `${title}: done.` })
    return true
  }

  private async submit(form: HTMLFormElement): Promise<void> {
    const { sheet } = this
    const action = form.dataset.form
    if (!sheet || action === undefined || this.state.isBusy) return
    const lacking = this.fields.lackingOf(form)
    if (lacking) {
      sheet.error = `${lacking.getAttribute('aria-label')}: ${lacking.validationMessage}`
      this.draw()
      shake(form)
      return lacking.focus()
    }
    const head = readFrame(sheet.text ?? '').root
    await this.act(action, { ...itemInputs(sheet.item), ...this.fields.inputsOf(form) }, head, sheet.item)
  }

  private changed(control: HTMLInputElement): void {
    const { sheet } = this
    const name = control.dataset.field
    if (!sheet || name === undefined) return
    const now = this.fields.valueOf(control)
    sheet.typed[name] = [now].flat()
    if (control.closest('form')) return
    const block = readFrame(sheet.text ?? '').nodes.get(name)?.block
    if (!block || (!value(block, 'action') && !this.toml?.actions[name])) return
    void this.press({ block, fallback: name, inputs: { 'openspot.value': now } })
  }

  private async search(query: string): Promise<void> {
    const { sheet } = this
    const { spot } = this.state
    if (!sheet || spot === undefined) return
    sheet.query = query
    if (!this.toml?.hears.includes(TEXT_EVENT)) return this.draw()
    const answer = await this.remote.call(spot, TEXT_EVENT, { 'openspot.value': query, 'openspot.route': sheet.route })
    if (sheet.query !== query) return
    if (answer.kind === 'frame') sheet.text = answer.text
    this.draw()
  }

  private openMenu(from: Element, item?: Block): void {
    const all = entriesOf(this.sheet?.text ?? '', this.toml, { item, isRoot: !this.sheet?.route })
    this.presses = all.map(({ press }) => () => void this.press(press))
    const { right, bottom } = from.getBoundingClientRect()
    const top = Math.max(8, Math.min(bottom + 4, innerHeight - all.length * 32 - 20))
    this.draw({ menu: { entries: all.map(({ entry }) => entry), right: innerWidth - right, top } })
    this.root.querySelector<HTMLElement>('.w-menu button')?.focus()
  }

  private blockOf(name: string): Block | undefined {
    const tree = readFrame(this.sheet?.text ?? '')
    return tree.rows.find((row) => id(row.block) === name)?.block ?? tree.nodes.get(name)?.block
  }

  private do(act: string, from: HTMLElement): void {
    if (act === 'sign-in' || act === 'have') void this.signIn()
    else if (act === 'new') this.draw({ screen: 'join', error: undefined })
    else if (act === 'door') this.close('sign-in')
    else if (act === 'sign-out') location.replace(location.pathname)
    else if (act === 'again') void this.load()
    else if (act === 'copy') void navigator.clipboard.writeText(from.dataset.copy ?? '').then(() => this.toasts.show({ words: 'Copied.' }), () => this.toasts.show({ words: 'Select the line and copy it.', isBad: true }))
    else if (act === 'undo') this.toasts.undo()
    else if (act === 'back') this.back()
    else if (act === 'spots') this.close()
    else if (act === 'actions') this.openMenu(from)
  }

  private back(): void {
    this.pop()
    if (this.sheet?.text === undefined) void this.show()
  }

  private close(screen = this.state.screen): void {
    history.replaceState(null, '', location.pathname)
    this.stack.clear()
    this.draw({ screen, spot: undefined, title: undefined })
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
      else if (more) this.openMenu(more, this.blockOf(more.dataset.more ?? ''))
      else if (press) this.pressed(press.dataset.press ?? '')
    })
    this.root.addEventListener('submit', (event) => {
      event.preventDefault()
      const form = event.target as HTMLFormElement
      if (form.dataset.act === 'join') void this.signIn(form.querySelector<HTMLInputElement>('[data-name]')?.value.trim() || 'Me')
      else void this.submit(form)
    })
    this.root.addEventListener('input', (event) => {
      const control = event.target as HTMLInputElement
      if (control.dataset.name !== undefined) this.state.name = control.value
      if (control.dataset.search === undefined && control.dataset.field === undefined) return
      if (control.closest('form')) return this.changed(control)
      clearTimeout(this.typing)
      const isTyped = control.matches('.w-text')
      const run = () => (control.dataset.search === undefined ? this.changed(control) : void this.search(control.value))
      if (isTyped) this.typing = setTimeout(run, control.dataset.search === undefined ? TYPING : 0)
      else if (control.type !== 'range') run()
    })
    this.root.addEventListener('change', (event) => {
      const control = event.target as HTMLInputElement
      if (control.type === 'range' && !control.closest('form')) this.changed(control)
    })
    new Keyboard(this.root, { confirm: () => this.confirm(), leave: () => (this.state.menu ? this.draw({ menu: undefined }) : this.back()) }).listen()
    addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible' && Date.now() - this.shownAt > STALE && this.sheet?.text && !this.sheet.text.startsWith('form=') && !this.state.isBusy) void this.show()
    })
  }

  private pressed(name: string): void {
    const block = this.blockOf(name)
    if (!block) return
    const isButton = block.fields[0].key === 'button'
    void this.press({ block, item: isButton ? undefined : block, fallback: isButton ? name : 'press' })
  }

  /** Saves the form that is shown, or else presses the button that takes ⌘↩. */
  private confirm(): void {
    const form = this.root.querySelector<HTMLFormElement>('.w-form')
    if (form) form.requestSubmit()
    const main = form ? undefined : [...readFrame(this.sheet?.text ?? '').nodes.values()].find((node) => node.kind === 'button' && value(node.block, 'shortcut') === 'cmd+return')
    if (main) this.pressed(main.id)
  }
}

const root = document.getElementById('page')
if (root) void new Page(root).start()
