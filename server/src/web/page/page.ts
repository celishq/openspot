import { type Block, id, value, values } from '../draw/blocks.ts'
import { menuOf } from '../draw/menu.ts'
import { labelOf } from '../draw/sheet.ts'
import { readFrame } from '../draw/tree.ts'
import { npub } from '../../nostr/key.ts'
import { commandOf } from '../client/command.ts'
import { countsDown } from '../client/countdown.ts'
import { type Action, actionsSheet, type Facts, factsOf, titled } from '../client/facts.ts'
import { type Inputs, Remote } from '../client/remote.ts'
import { Session } from '../client/session.ts'
import { type Entry, page, type Sheet, type State, type Toast } from '../client/view.ts'
import { morph } from './morph.ts'
import { Places, shake, slide } from './motion.ts'
import { passkeys } from './passkeys.ts'

/** How long a press that can be undone waits, and how long a toast stays, in milliseconds. */
const UNDO = 5000
const TOAST = 4000
const TYPING = 300
const STALE = 5000
const LONG_LIST = 7

const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgent)

const NAME = 'openspot.name'
const TEXT_EVENT = 'openspot.sheet.text'

/** What a press runs: the block pressed, the item it acts on, and the action it runs when its block names none. */
interface Press {
  block: Block
  item?: Block
  fallback: string
  inputs?: Inputs
}

const messageOf = (error: unknown) => (error instanceof Error ? error.message : String(error))

const dataOf = (block?: Block): Inputs =>
  Object.fromEntries((block?.fields ?? []).filter(({ key }) => key.startsWith('data.')).map((field) => [`openspot.item.${field.key}`, field.value]))

const itemInputs = (item?: Block): Inputs => (item ? { 'openspot.item': id(item), ...dataOf(item) } : {})

/** The page of a server in a browser: what it shows, and what each press of a person does. */
class Page {
  private readonly root: HTMLElement
  private readonly remote = new Remote(location.origin)
  private facts?: Facts
  private count = 0
  private shownAt = 0
  private undone?: (isUndone: boolean) => void
  private presses: (() => void)[] = []
  private typing?: ReturnType<typeof setTimeout>
  private leaving?: ReturnType<typeof setTimeout>
  private readonly state: State = { host: location.host, sheets: [], hasActions: false, searches: false, isBusy: false, name: localStorage.getItem(NAME) ?? '', isJoining: false, isAtDoor: false, now: Date.now() }

  constructor(root: HTMLElement) {
    this.root = root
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
    return this.state.sheets.at(-1)
  }

  private draw(change: Partial<State> = {}): void {
    Object.assign(this.state, change)
    const text = this.sheet?.text ?? ''
    const items = readFrame(text).rows.length
    this.state.hasActions = this.entries().length > 0
    this.state.searches = this.sheet !== undefined && (items > LONG_LIST || this.sheet.query !== '' || this.facts?.hears.includes(TEXT_EVENT) === true || /^variant=search$/m.test(text))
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
      const { rows } = readFrame(await this.remote.spots())
      this.draw({ spots: rows.map((row) => row.block), error: undefined })
      const wanted = decodeURIComponent(location.hash.slice(2))
      if (wanted && rows.some((row) => id(row.block) === wanted)) await this.open(wanted)
    } catch (error) {
      this.draw({ spots: [], error: messageOf(error) })
    }
  }

  private async signIn(name?: string): Promise<void> {
    if (this.state.isBusy) return
    this.draw({ isBusy: true, error: undefined })
    try {
      this.remote.session = await Session.open(passkeys, name)
      if (name !== undefined) localStorage.setItem(NAME, name)
      this.draw({ npub: npub(this.remote.session.key.pubkey), name: name ?? this.state.name, isJoining: false, isAtDoor: false, sheets: [], spot: undefined })
      await this.load()
    } catch (error) {
      this.draw({ error: messageOf(error) })
    } finally {
      this.draw({ isBusy: false })
    }
  }

  private async open(spot: string): Promise<void> {
    history.replaceState(null, '', `#/${encodeURIComponent(spot)}`)
    this.facts = undefined
    const block = this.state.spots?.find((each) => id(each) === spot)
    this.draw({ spot, title: block && labelOf(block), sheets: [], menu: undefined })
    const sheet = this.push({ route: '' })
    try {
      const facts = factsOf(spot, await this.remote.toml(spot))
      if (this.sheet !== sheet) return
      this.facts = facts
      await this.show()
    } catch (error) {
      sheet.error = messageOf(error)
      this.draw()
    }
  }

  private push(given: Partial<Sheet> & { route: string }): Sheet {
    const sheet: Sheet = { id: ++this.count, query: '', typed: {}, ...given }
    this.draw({ sheets: [...this.state.sheets, sheet], menu: undefined })
    if (this.state.sheets.length > 1) slide(this.root.querySelector('.w-sheet'), false)
    return sheet
  }

  private pop(toRoot = false): void {
    if (this.state.sheets.length < 2) return
    this.draw({ sheets: this.state.sheets.slice(0, toRoot ? 1 : -1), menu: undefined })
    slide(this.root.querySelector('.w-sheet'), true)
  }

  /** Draws the shown sheet again from what `show` says now. */
  private async show(): Promise<void> {
    const { sheet, facts } = this
    const { spot } = this.state
    if (!sheet || !facts || spot === undefined) return
    const answer = await this.remote.call(spot, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': sheet.route, ...(sheet.query ? { 'openspot.query': sheet.query } : {}) })
    this.shownAt = Date.now()
    sheet.error = undefined
    if (answer.kind === 'error') {
      if (sheet.text !== undefined) this.toast({ words: answer.text, isBad: true, link: answer.link })
      else sheet.error = answer.text
    } else if (answer.kind === 'nothing') sheet.text = !sheet.route && titled(facts).length ? actionsSheet(facts) : 'frame=\n'
    else sheet.text = answer.text
    this.draw()
  }

  private toast(toast: Omit<Toast, 'id'>, stays = TOAST): void {
    clearTimeout(this.leaving)
    this.draw({ toast: { id: ++this.count, ...toast } })
    this.leaving = setTimeout(() => this.draw({ toast: undefined }), stays)
  }

  /** Waits while a person may undo `words`; whether they let it go on. */
  private async waits(words: string): Promise<boolean> {
    this.toast({ words, waits: UNDO }, UNDO)
    const isUndone = await new Promise<boolean>((resolve) => {
      this.undone = resolve
      setTimeout(() => resolve(false), UNDO)
    })
    this.undone = undefined
    if (isUndone) this.draw({ toast: undefined })
    return !isUndone
  }

  private async press({ block, item, fallback, inputs = {} }: Press): Promise<void> {
    const commands = values(block, 'action')
    const given = { ...itemInputs(item), ...dataOf(block), ...inputs }
    for (const text of commands.length ? commands : [fallback]) {
      const command = commandOf(text)
      if (command.does === 'nothing') return this.toast({ words: `${labelOf(block)} works only in the Mac app.`, isBad: true })
      if (command.does === 'back') this.pop(command.toRoot)
      else if (command.does === 'push') {
        if (command.replaces) this.state.sheets.pop()
        this.push({ route: command.route, title: command.title ?? labelOf(block), query: command.query ?? '' })
        await this.show()
      } else if (!(await this.act(command.action, given, block, item))) return
    }
  }

  /** Runs an action, and shows what it answers; whether it was done. A press while another runs does nothing. */
  private async act(action: string, inputs: Inputs, block?: Block, item?: Block): Promise<boolean> {
    const { spot } = this.state
    const from = this.sheet
    if (this.state.isBusy || spot === undefined || !from) return false
    const declared: Action | undefined = this.facts?.actions[action]
    const confirm = (block && value(block, 'confirm')) ?? declared?.confirm
    let isDone = false
    this.draw({ isBusy: true, waits: (block && value(block, 'wait')) ?? undefined, menu: undefined })
    try {
      if (confirm && !(await this.waits(confirm))) return false
      await this.remote.session?.confirm()
      const answer = await this.remote.call(spot, action, { ...inputs, ...(from.route ? { 'openspot.route': from.route } : {}) })
      isDone = answer.kind !== 'error'
      if (this.sheet !== from) return isDone
      return await this.take(answer, from, declared?.title ?? (block ? labelOf(block) : action), item)
    } catch (error) {
      this.toast({ words: messageOf(error), isBad: true })
      return false
    } finally {
      if (!isDone) this.restore()
      this.draw({ isBusy: false, waits: undefined })
    }
  }

  private async take(answer: Awaited<ReturnType<Remote['call']>>, from: Sheet, title: string, item?: Block): Promise<boolean> {
    const isForm = from.text?.startsWith('form=') === true
    if (answer.kind === 'error') {
      if (isForm) {
        from.error = answer.text
        this.draw()
        shake(this.root.querySelector('.w-form'))
      } else this.toast({ words: answer.text, isBad: true, link: answer.link })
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
    if (isForm && answer.kind !== 'frame') this.toast({ words: `${title}: done.` })
    return true
  }

  private async submit(form: HTMLFormElement): Promise<void> {
    const { sheet } = this
    const action = form.dataset.form
    if (!sheet || action === undefined || this.state.isBusy) return
    const lacking = [...form.querySelectorAll<HTMLInputElement>('[data-field]')].find((field) => !field.checkValidity())
    if (lacking) {
      sheet.error = `${lacking.getAttribute('aria-label')}: ${lacking.validationMessage}`
      this.draw()
      shake(form)
      return lacking.focus()
    }
    const inputs: Inputs = {}
    for (const field of form.querySelectorAll<HTMLInputElement>('[data-field]')) inputs[field.dataset.field ?? ''] = this.valueOf(field)
    const head = readFrame(sheet.text ?? '').root
    await this.act(action, { ...itemInputs(sheet.item), ...inputs }, head, sheet.item)
  }

  /** What the field that `control` belongs to holds: a switch says true or false, and a list each value chosen. */
  private valueOf(control: HTMLInputElement): string | string[] {
    const name = control.dataset.field ?? ''
    const all = [...this.root.querySelectorAll<HTMLInputElement>(`[data-field="${CSS.escape(name)}"]`)]
    if (control.type === 'radio') return all.find((each) => each.checked)?.value ?? ''
    if (control.type === 'checkbox') return control.dataset.type?.startsWith('[') ? all.filter((each) => each.checked).map((each) => each.value) : String(control.checked)
    return control.value
  }

  private changed(control: HTMLInputElement): void {
    const { sheet } = this
    const name = control.dataset.field
    if (!sheet || name === undefined) return
    const now = this.valueOf(control)
    sheet.typed[name] = [now].flat()
    if (control.closest('form')) return
    const block = readFrame(sheet.text ?? '').nodes.get(name)?.block
    if (!block || (!value(block, 'action') && !this.facts?.actions[name])) return
    void this.press({ block, fallback: name, inputs: { 'openspot.value': now } })
  }

  /** Gives each control outside a form back what the frame says it holds, after a change that was refused. */
  private restore(): void {
    for (const control of this.root.querySelectorAll<HTMLInputElement | HTMLSelectElement>('.w-sheet [data-field]')) {
      if (control.closest('form') || control === document.activeElement && control.matches('.w-text')) continue
      if (control instanceof HTMLSelectElement) control.value = control.querySelector<HTMLOptionElement>('option[selected]')?.value ?? ''
      else if (control.type === 'checkbox' || control.type === 'radio') control.checked = control.defaultChecked
      else control.value = control.defaultValue
    }
  }

  private async search(query: string): Promise<void> {
    const { sheet } = this
    const { spot } = this.state
    if (!sheet || spot === undefined) return
    sheet.query = query
    if (!this.facts?.hears.includes(TEXT_EVENT)) return this.draw()
    const answer = await this.remote.call(spot, TEXT_EVENT, { 'openspot.value': query, 'openspot.route': sheet.route })
    if (sheet.query !== query) return
    if (answer.kind === 'frame') sheet.text = answer.text
    this.draw()
  }

  /** What the menu of the spot, or of `item`, offers. */
  private entries(item?: Block): { entry: Entry; press: Press }[] {
    const menu = menuOf(this.sheet?.text ?? '')
    const blocks = (item ? menu.ofItem(item) : menu.ofSpot).map((block) => ({
      entry: { label: labelOf(block), icon: value(block, 'icon'), isBad: this.facts?.actions[id(block)]?.destructive === true },
      press: { block, item, fallback: id(block) },
    }))
    if (item || !this.facts || this.sheet?.route) return blocks
    const lines = new Set((this.sheet?.text ?? '').split('\n'))
    const actions = titled(this.facts).filter(([name]) => !lines.has(`action=${name}`) && !lines.has(`button=${name}`))
    return [...blocks, ...actions.map(([name, action]) => ({
      entry: { label: action.title ?? name, icon: action.icon, isBad: action.destructive === true },
      press: { block: { fields: [{ key: 'button', value: name }, { key: 'title', value: action.title ?? name }], children: [] }, fallback: name },
    }))]
  }

  private openMenu(from: Element, item?: Block): void {
    const all = this.entries(item)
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
    else if (act === 'new') this.draw({ isJoining: true, isAtDoor: true, error: undefined })
    else if (act === 'door') this.draw({ isAtDoor: true, sheets: [], spot: undefined, title: undefined })
    else if (act === 'sign-out') location.replace(location.pathname)
    else if (act === 'again') void this.load()
    else if (act === 'copy') void navigator.clipboard.writeText(from.dataset.copy ?? '').then(() => this.toast({ words: 'Copied.' }), () => this.toast({ words: 'Select the line and copy it.', isBad: true }))
    else if (act === 'undo') this.undone?.(true)
    else if (act === 'back') this.back()
    else if (act === 'spots') this.close()
    else if (act === 'actions') this.openMenu(from)
  }

  private back(): void {
    this.pop()
    if (this.sheet?.text === undefined) void this.show()
  }

  private close(): void {
    history.replaceState(null, '', location.pathname)
    this.draw({ sheets: [], spot: undefined, title: undefined })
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
    addEventListener('keydown', (event) => this.key(event))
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

  private key(event: KeyboardEvent): void {
    if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) {
      const form = this.root.querySelector<HTMLFormElement>('.w-form')
      if (form) form.requestSubmit()
      else {
        const main = [...readFrame(this.sheet?.text ?? '').nodes.values()].find((node) => node.kind === 'button' && value(node.block, 'shortcut') === 'cmd+return')
        if (main) this.pressed(main.id)
      }
    } else if (event.key === 'Escape') {
      if (this.state.menu) this.draw({ menu: undefined })
      else this.back()
    } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') this.step(event)
  }

  private step(event: KeyboardEvent): void {
    const active = document.activeElement
    if (!active?.matches('.w-press, .w-menu button, .w-search')) return
    const all = [...this.root.querySelectorAll<HTMLElement>(active.closest('.w-menu') ? '.w-menu button' : active.closest('.w-list') ? '.w-list .w-press' : '.w-open .w-press')]
    const next = all[all.indexOf(active as HTMLElement) + (event.key === 'ArrowDown' ? 1 : -1)]
    if (!next) return
    event.preventDefault()
    next.focus()
  }
}

const root = document.getElementById('page')
if (root) void new Page(root).start()
