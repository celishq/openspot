import { type Block, labelOf, value, values } from '../../frame/blocks.ts'
import type { Answer } from '../../frame/answer.ts'
import { commandOf } from '../../frame/command.ts'
import { Frame } from '../../frame/frame.ts'
import { SpotToml } from '../../spots/spot-toml.ts'
import { actionsSheet, titled } from '../actions.ts'
import type { Spot } from '../board/spot.ts'
import type { Inputs, RemoteSpots } from '../remote-spots.ts'
import type { Sheet, State } from '../view.ts'
import type { Fields } from './fields.ts'
import { messageOf } from './message.ts'
import { shake, slide } from './motion.ts'
import { entriesOf, inputsOf, itemInputs, type Press } from './press.ts'
import { Stack } from './stack.ts'
import type { Toasts } from './toasts.ts'

/** How old a sheet is when it's asked for again, in milliseconds, and how many rows it shows before it can be searched. */
const STALE = 5000
const LONG_LIST = 7

const TEXT_EVENT = 'openspot.sheet.text'
const EMPTY = new Frame('')

/** The page around an open spot: where it is drawn, and what it shares with the rest. */
export interface Surroundings {
  readonly root: HTMLElement
  readonly fields: Fields
  readonly toasts: Toasts
  readonly remote: RemoteSpots
  /** Whether something runs, so no press starts another. */
  readonly isBusy: boolean
  draw: (change?: Partial<State>) => void
}

/** The spot that a person has open: its sheets, and what each press on them does. */
export class OpenSpot {
  readonly id: string
  readonly title: string
  readonly icon: string
  private readonly page: Surroundings
  private readonly stack = new Stack()
  private toml?: SpotToml
  private shownAt = 0

  constructor(page: Surroundings, { id, title, icon }: Spot) {
    this.page = page
    this.id = id
    this.title = title
    this.icon = icon
  }

  /** Reads what the spot says of itself, and shows its first sheet. */
  async open(): Promise<void> {
    const sheet = this.push({ route: '' })
    try {
      const toml = new SpotToml(await this.page.remote.toml(this.id))
      if (this.sheet !== sheet) return
      this.toml = toml
      await this.show()
    } catch (error) {
      sheet.error = messageOf(error)
      this.page.draw()
    }
  }

  /** Leaves the spot, so nothing that still runs shows on it. */
  close(): void {
    this.stack.clear()
  }

  get sheets(): Sheet[] {
    return this.stack.sheets
  }

  /** The frame of the shown sheet, or an empty one until it comes. */
  get frame(): Frame {
    return this.sheet?.frame ?? EMPTY
  }

  /** The lines of the menu of `item`, or of the spot, each with its press. */
  entries(item?: Block) {
    return entriesOf(this.frame, this.toml, { item, isRoot: !this.sheet?.route })
  }

  /** Whether the shown sheet can be searched. */
  get searches(): boolean {
    return this.sheet !== undefined && (this.frame.tree.rows.length > LONG_LIST || this.sheet.query !== '' || this.hearsText || this.frame.searches)
  }

  private get hearsText(): boolean {
    return this.toml?.hears.includes(TEXT_EVENT) === true
  }

  private get sheet(): Sheet | undefined {
    return this.stack.shown
  }

  private push(given: Partial<Sheet> & { route: string }, replaces = false): Sheet {
    const sheet = this.stack.push(given, replaces)
    this.page.draw({ menu: undefined })
    if (this.stack.sheets.length > 1) slide(this.page.root.querySelector('.w-sheet'), false)
    return sheet
  }

  private pop(toRoot = false): void {
    if (!this.stack.pop(toRoot)) return
    this.page.draw({ menu: undefined })
    slide(this.page.root.querySelector('.w-sheet'), true)
  }

  /** Draws the shown sheet again from what `show` says now. */
  private async show(): Promise<void> {
    const { sheet, toml } = this
    if (!sheet || !toml) return
    const answer = await this.page.remote.call(this.id, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': sheet.route, ...(sheet.query ? { 'openspot.query': sheet.query } : {}) })
    this.shownAt = Date.now()
    sheet.error = undefined
    if (answer.kind === 'error') {
      if (sheet.frame !== undefined) this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
      else sheet.error = answer.text
    } else if (answer.kind === 'nothing') sheet.frame = !sheet.route && titled(toml).length ? actionsSheet(toml) : new Frame('frame=\n')
    else sheet.frame = new Frame(answer.text)
    this.page.draw()
  }

  /** Runs each command of `press` in turn, until one fails or the person leaves the spot. */
  async press(press: Press): Promise<void> {
    const { block, item, fallback } = press
    const commands = values(block, 'action')
    const given = inputsOf(press)
    for (const text of commands.length ? commands : [fallback]) {
      if (!this.sheet) return
      const command = commandOf(text)
      if (command.does === 'nothing') return this.page.toasts.show({ words: `${labelOf(block)} works only in the Mac app.`, isBad: true })
      if (command.does === 'back') this.pop(command.toRoot)
      else if (command.does === 'push') {
        this.push({ route: command.route, title: command.title ?? labelOf(block), query: command.query ?? '' }, command.replaces)
        await this.show()
      } else if (!(await this.act(command.action, given, block, item))) return
    }
  }

  /** Runs an action, and shows what it answers; whether it was done. A press while another runs does nothing. */
  private async act(action: string, inputs: Inputs, block?: Block, item?: Block): Promise<boolean> {
    const from = this.sheet
    if (this.page.isBusy || !from) return false
    const declared = this.toml?.actions[action]
    const confirm = (block && value(block, 'confirm')) ?? declared?.confirm
    let isDone = false
    this.page.draw({ isBusy: true, waits: (block && value(block, 'wait')) ?? undefined, menu: undefined })
    try {
      if (confirm && !(await this.page.toasts.waits(confirm))) return false
      await this.page.remote.session?.confirm()
      const answer = await this.page.remote.call(this.id, action, { ...inputs, ...(from.route ? { 'openspot.route': from.route } : {}) })
      isDone = answer.kind !== 'error'
      if (this.sheet !== from) return isDone
      return await this.take(answer, from, declared?.title ?? (block ? labelOf(block) : action), item)
    } catch (error) {
      this.page.toasts.show({ words: messageOf(error), isBad: true })
      return false
    } finally {
      if (!isDone) this.page.fields.restore()
      this.page.draw({ isBusy: false, waits: undefined })
    }
  }

  private async take(answer: Answer, from: Sheet, title: string, item?: Block): Promise<boolean> {
    const isForm = from.frame?.isForm === true
    if (answer.kind === 'error') {
      if (isForm) {
        from.error = answer.text
        this.page.draw()
        shake(this.page.root.querySelector('.w-form'))
      } else this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
      return false
    }
    if (answer.kind === 'form') {
      if (isForm) Object.assign(from, { frame: new Frame(answer.text), typed: {}, error: undefined })
      else this.push({ route: from.route, title, frame: new Frame(answer.text), item })
      this.page.draw()
      this.page.root.querySelector<HTMLElement>('.w-form [data-field]')?.focus()
      return true
    }
    if (isForm) this.pop()
    if (answer.kind === 'frame') {
      const shown = this.sheet
      if (shown) shown.frame = new Frame(answer.text)
      this.page.draw()
    } else await this.show()
    if (isForm && answer.kind !== 'frame') this.page.toasts.show({ words: `${title}: done.` })
    return true
  }

  async submit(form: HTMLFormElement): Promise<void> {
    const { sheet } = this
    const action = form.dataset.form
    if (!sheet || action === undefined || this.page.isBusy) return
    const lacking = this.page.fields.lackingOf(form)
    if (lacking) {
      sheet.error = `${lacking.getAttribute('aria-label')}: ${lacking.validationMessage}`
      this.page.draw()
      shake(form)
      return lacking.focus()
    }
    await this.act(action, { ...itemInputs(sheet.item), ...this.page.fields.inputsOf(form) }, this.frame.tree.root, sheet.item)
  }

  /** Keeps what a person typed in `control`, and runs its action when it stands outside a form. */
  changed(control: HTMLInputElement): void {
    const { sheet } = this
    const name = control.dataset.field
    if (!sheet || name === undefined) return
    const now = this.page.fields.valueOf(control)
    sheet.typed[name] = [now].flat()
    if (control.closest('form')) return
    const block = this.frame.tree.nodes.get(name)?.block
    if (!block || (!value(block, 'action') && !this.toml?.actions[name])) return
    void this.press({ block, fallback: name, inputs: { 'openspot.value': now } })
  }

  async search(query: string): Promise<void> {
    const { sheet } = this
    if (!sheet) return
    sheet.query = query
    if (!this.hearsText) return this.page.draw()
    const answer = await this.page.remote.call(this.id, TEXT_EVENT, { 'openspot.value': query, 'openspot.route': sheet.route })
    if (sheet.query !== query) return
    if (answer.kind === 'frame') sheet.frame = new Frame(answer.text)
    this.page.draw()
  }

  back(): void {
    this.pop()
    if (this.sheet?.frame === undefined) void this.show()
  }

  /** Asks for the shown sheet again when it's old, but not for a form, which a person may be filling in. */
  refresh(): void {
    if (Date.now() - this.shownAt > STALE && this.sheet?.frame && !this.frame.isForm && !this.page.isBusy) void this.show()
  }

  /** Presses the row or the part `name`. */
  pressed(name: string): void {
    const block = this.frame.find(name)
    if (!block) return
    const isButton = block.fields[0].key === 'button'
    void this.press({ block, item: isButton ? undefined : block, fallback: isButton ? name : 'press' })
  }

  /** Presses the button that takes ⌘↩, if there is one. */
  confirm(): void {
    const main = [...this.frame.tree.nodes.values()].find((node) => node.kind === 'button' && value(node.block, 'shortcut') === 'cmd+return')
    if (main) this.pressed(main.id)
  }
}
