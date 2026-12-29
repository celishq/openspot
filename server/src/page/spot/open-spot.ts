import type { Answer } from '../../frame/answer.ts'
import { type Block, labelOf, value, values } from '../../frame/blocks.ts'
import { commandOf } from '../../frame/command.ts'
import { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { Motion } from '../drawing/motion.ts'
import type { Turn } from '../drawing/page-turn.ts'
import { Latest } from '../latest.ts'
import type { MenuLine } from '../menu.ts'
import { messageOf } from '../message.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import type { Inputs, RemoteSpots } from '../remote-spots.ts'
import { soon } from '../soon.ts'
import type { Toasts } from '../toasts.ts'
import type { State } from '../view.ts'
import { actionsSheet, titled } from './actions.ts'
import type { Fields } from './fields.ts'
import type { KeptSheets } from './kept-sheets.ts'
import type { OpenState, Sheet } from './opened.ts'
import { inputsOf, itemInputs, menuOf, type Press } from './press.ts'
import { Stack } from './stack.ts'

/** How old a sheet is when it's asked for again, in milliseconds, and how many rows it shows before it can be searched. */
const STALE = 5000
const LONG_LIST = 7

/** How long a press waits for the sheet it opens before that shows with nothing on it, in milliseconds. */
const SOON = 150

const TEXT_EVENT = 'openspot.sheet.text'
const EMPTY = new Frame('')

/** The page around an open spot: where it is drawn, and what it shares with the rest. */
export interface Surroundings {
  readonly root: HTMLElement
  readonly motion: Motion
  readonly fields: Fields
  readonly toasts: Toasts
  readonly remote: RemoteSpots
  readonly kept: KeptSheets
  /** Whether something runs, so no press starts another. */
  readonly isBusy: boolean
  draw: (change?: Partial<State>) => void
  /** Brings the first sheet of the open spot out of its card. */
  grows: () => void
  /** Hears that an action of the spot `id` was done. */
  acted: (id: string) => void
}

/** The spot that a person has open: its sheets, and what each press on them does. */
export class OpenSpot {
  readonly id: string
  readonly title: string
  readonly icon: string
  private readonly page: Surroundings
  private readonly stack = new Stack()
  private toml?: SpotToml
  private reading?: Promise<void>
  private shownAt = 0
  /** The moves of the person from sheet to sheet, so one that they left behind never shows. */
  private readonly moves = new Latest()

  constructor(page: Surroundings, { id, title, icon }: RemoteSpot) {
    this.page = page
    this.id = id
    this.title = title
    this.icon = icon
  }

  /** Reads what the spot says of itself, and shows its first sheet. */
  async open(): Promise<void> {
    this.start()
    await this.enterSheet(this.stack.make({ route: '' }))
  }

  /** Opens by `press`, one that the board or a search offers: on the sheet that it leads to, or on the first one, where its action runs. */
  async enter(press: Press): Promise<void> {
    this.start()
    if (commandOf(values(press.block, 'action')[0] ?? press.fallback).does === 'run') await this.enterSheet(this.stack.make({ route: '' }))
    await this.press(press)
  }

  private start(): void {
    this.toml = this.page.remote.tomls.get(this.id)
    this.reading = this.read()
    this.reading.catch(() => undefined)
  }

  private async read(): Promise<void> {
    this.toml = await this.page.remote.toml(this.id)
  }

  /** Leaves the spot, so nothing that still runs shows on it. */
  close(): void {
    this.moves.next()
    this.stack.clear()
  }

  get isOpen(): boolean {
    return this.sheet !== undefined
  }

  get state(): OpenState {
    const { id, title, icon, searches } = this
    return { id, title, icon, sheets: this.stack.sheets, at: this.stack.at, hasActions: this.menu().length > 0, searches }
  }

  /** Whether the shown sheet came out of another. */
  get isDeep(): boolean {
    return this.stack.at > 0
  }

  /** The frame of the shown sheet, or an empty one until it comes. */
  get frame(): Frame {
    return this.sheet?.frame ?? EMPTY
  }

  /** The menu of `item`, or of the spot. */
  menu(item?: Block): MenuLine[] {
    return menuOf(this.frame, this.toml, (press) => void this.press(press), { item, isRoot: !this.sheet?.route })
  }

  /** Whether the shown sheet can be searched. */
  private get searches(): boolean {
    return this.sheet !== undefined && (this.frame.tree.rows.length > LONG_LIST || this.sheet.query !== '' || this.hearsText || this.frame.searches)
  }

  private get hearsText(): boolean {
    return this.toml?.hears.includes(TEXT_EVENT) === true
  }

  private get sheet(): Sheet | undefined {
    return this.stack.shown
  }

  /** Shows `sheet` as it last was, or once its answer is there; one that takes longer shows with nothing on it first. */
  private async enterSheet(sheet: Sheet, replaces = false): Promise<void> {
    const isWanted = this.moves.next()
    sheet.frame = this.page.kept.of(this.id, sheet)
    const work = this.show(sheet)
    if (!sheet.frame) await soon(work, SOON)
    if (!isWanted()) return
    this.push(sheet, replaces)
    await work
  }

  private push(sheet: Sheet, replaces = false): void {
    const isFirst = !this.sheet
    const show = () => {
      this.stack.push(sheet, replaces)
      this.page.draw({ menu: undefined })
    }
    if (isFirst || replaces) show()
    else this.page.motion.turn('push', show)
    if (isFirst) this.page.grows()
  }

  private pop(toRoot = false): void {
    this.move(() => this.stack.pop(toRoot), 'pop')
  }

  /** Goes `by` sheets forward, or back, and keeps the one it leaves. */
  turn(by: number): void {
    if (!this.page.isBusy && this.move(() => this.stack.turn(by), by < 0 ? 'back' : 'forward')) this.renew()
  }

  /** Changes the shown sheet by `step`; whether there was another. */
  private move(step: () => boolean, turn: Turn): boolean {
    const from = this.stack.shown
    let isDone = false
    this.moves.next()
    this.page.motion.turn(turn, () => {
      isDone = step()
      if (isDone) this.page.draw({ menu: undefined })
    })
    return isDone && this.stack.shown !== from
  }

  /** Asks for the shown sheet again, but not for a form, which a person may be filling in. */
  private renew(): void {
    if (!this.frame.isForm) void this.show()
  }

  /** Draws `sheet` again from what `show` says now. */
  private async show(sheet = this.sheet): Promise<void> {
    if (!sheet) return
    const isNewest = sheet.asks.next()
    const [answer, fault] = await Promise.all([
      this.page.remote.call(this.id, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': sheet.route, ...(sheet.query ? { 'openspot.query': sheet.query } : {}) }),
      this.toml ? undefined : this.reading?.then(() => undefined, messageOf),
    ])
    if (!isNewest()) return
    this.shownAt = Date.now()
    sheet.error = undefined
    if (fault) sheet.error = fault
    else if (answer.kind === 'error') {
      if (sheet.frame === undefined) sheet.error = answer.text
      else if (sheet === this.sheet) this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
    } else if (answer.kind === 'nothing') sheet.frame = !sheet.route && this.toml && titled(this.toml).length ? actionsSheet(this.toml) : new Frame('frame=\n')
    else sheet.frame = new Frame(answer.text)
    if (answer.kind !== 'error') this.page.kept.keep(this.id, sheet)
    if (sheet === this.sheet) this.page.draw()
  }

  /** Runs each command of `press` in turn, until one fails or the person leaves the spot. */
  async press(press: Press): Promise<void> {
    const { block, item, fallback } = press
    const commands = values(block, 'action')
    const given = inputsOf(press)
    for (const [index, text] of (commands.length ? commands : [fallback]).entries()) {
      if (index && !this.sheet) return
      const command = commandOf(text)
      if (command.does === 'nothing') return this.page.toasts.show({ words: `${labelOf(block)} works only in the Mac app.`, isBad: true })
      if (command.does === 'back') this.pop(command.toRoot)
      else if (command.does === 'push') {
        await this.enterSheet(this.stack.make({ route: command.route, title: command.title ?? labelOf(block), query: command.query ?? '' }), command.replaces)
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
    const waits = (block && value(block, 'wait')) ?? 'Working…'
    this.page.draw({ isBusy: true, waits: confirm ? undefined : waits, menu: undefined })
    try {
      if (confirm && !(await this.page.toasts.waits(confirm))) return false
      if (confirm) this.page.draw({ waits })
      await this.page.remote.session?.confirm()
      const answer = await this.page.remote.call(this.id, action, { ...inputs, ...(from.route ? { 'openspot.route': from.route } : {}) })
      isDone = answer.kind !== 'error'
      if (isDone) {
        this.page.kept.forget()
        this.page.acted(this.id)
      }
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
        this.page.motion.shake()
      } else this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
      return false
    }
    if (answer.kind === 'form') {
      if (isForm) Object.assign(from, { frame: new Frame(answer.text), typed: {}, error: undefined })
      else this.push(this.stack.make({ route: from.route, title, frame: new Frame(answer.text), item }))
      this.page.draw()
      this.page.root.querySelector<HTMLElement>('.w-form [data-field]')?.focus()
      return true
    }
    if (isForm) this.pop()
    if (answer.kind === 'frame') {
      const shown = this.sheet
      if (shown) {
        shown.asks.next()
        shown.frame = new Frame(answer.text)
      }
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
      this.page.motion.shake()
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
    this.renew()
  }

  /** Remembers that a person is on the row or the button `name`. */
  chose(name?: string): void {
    if (this.sheet && name !== undefined) this.sheet.chosen = name
  }

  get chosen(): string | undefined {
    return this.sheet?.chosen
  }

  /** Asks for the shown sheet again when it's old, but not for a form, which a person may be filling in. */
  refresh(): void {
    if (Date.now() - this.shownAt > STALE && this.sheet?.frame && !this.frame.isForm && !this.page.isBusy) void this.show()
  }

  /** Presses the row or the part `name`. */
  pressed(name: string): void {
    this.chose(name)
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
