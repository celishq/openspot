import type { Answer } from '../../frame/answer.ts'
import { type Block, isHeading, id, labelOf, value, values, word } from '../../frame/blocks.ts'
import { commandOf } from '../../frame/command.ts'
import { Frame } from '../../frame/frame.ts'
import { filesTaken } from '../../frame/html/file-field.ts'
import { finds } from '../../frame/finds.ts'
import type { Table } from '../../frame/html/table.ts'
import type { MenuLine } from '../acts/action-menu.ts'
import type { Motion } from '../motion/motion.ts'
import { messageOf } from '../message.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import type { Inputs, RemoteSpots } from '../remote-spots.ts'
import type { Toasts } from '../toasts.ts'
import type { State } from '../view.ts'
import { AddedFiles } from './added-files.ts'
import { type Fields, USABLE } from './fields.ts'
import type { Hints } from './hints.ts'
import type { KeptSheets } from './kept-sheets.ts'
import type { OpenState } from './opened.ts'
import { aboutOf, filled, inputsOf, itemsInputs, menuOf, type Press } from './press.ts'
import { send } from './send-file.ts'
import { Sheet } from './sheet.ts'
import { Sheets } from './sheets.ts'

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
  /** Draws once for all that asks before the next frame of the screen. */
  drawSoon: () => void
  /** Brings the first sheet of the open spot out of its card. */
  grows: () => void
  /** Hears that an action of the spot `id` was done. */
  acted: (id: string) => void
}

/** The spot that a person has open: what each press on its sheets does, and what its actions answer. */
export class OpenSpot {
  readonly id: string
  readonly title: string
  readonly icon: string
  private readonly page: Surroundings
  readonly sheets: Sheets
  /** Whether a form waits for its files to be sent before it goes. */
  private isWaiting = false

  constructor(page: Surroundings, { id, title, icon }: RemoteSpot) {
    this.page = page
    this.id = id
    this.title = title
    this.icon = icon
    this.sheets = new Sheets(page, id)
  }

  /** Shows its first sheet. */
  async open(): Promise<void> {
    await this.sheets.enter(new Sheet({ route: '' }))
  }

  /** Opens by `press`, one that the board or a search offers: on the sheet that it leads to, or on the first one, where its action runs. */
  async enter(press: Press): Promise<void> {
    if (commandOf(values(press.block, 'action')[0] ?? press.fallback).does === 'run') await this.open()
    await this.press(press)
  }

  /** Leaves the spot, so nothing that still runs shows on it. */
  close(): void {
    this.sheets.clear()
  }

  get isOpen(): boolean {
    return this.sheets.flow.shown !== undefined
  }

  get state(): OpenState {
    const { id, title, icon, sheets: { flow, searches, findsRows } } = this
    return { id, title, icon, sheets: flow.sheets, at: flow.at, searches, findsRows, table: this.table, width: flow.shown?.width(innerWidth), selected: this.selected, hints: this.hints }
  }

  private get table(): Table | undefined {
    return this.sheets.flow.shown?.table(innerWidth)
  }

  private get hints(): Hints | undefined {
    const { frame, sheets: { flow, toml } } = this
    if (!flow.shown?.frame || frame.isForm) return undefined
    const row = frame.tree.rows.find(({ block }) => word(block) === 'item' && value(block, 'selectable') !== 'false' && !isHeading(block))?.block
    const command = row && commandOf(values(row, 'action')[0] ?? id(row))
    const opens = command?.does === 'push' ? 'Open' : command?.does === 'run' ? toml?.actions[command.action]?.title : undefined
    return { opens, picks: 'showPicker' in HTMLSelectElement.prototype ? '↩' : 'Space', hasMenu: (row !== undefined && this.menu(row).length > 0) || this.menu().length > 0, selected: frame.selects ? flow.shown.selection.size : undefined }
  }

  /** Whether the shown sheet came out of another. */
  get isDeep(): boolean {
    return this.sheets.flow.at > 0
  }

  get frame(): Frame {
    return this.sheets.frame
  }

  /** The ids of the selected rows, where they can be. */
  get selected(): ReadonlySet<string> | undefined {
    return this.frame.selects ? this.sheets.flow.shown?.selection.ids : undefined
  }

  /** The menu of `item`, or unless it's asked for alone of the rows selected in its place, or of the spot, with a line for each column that its list can be sorted by. A table with no other act has no menu, since its titles sort it. */
  menu(item?: Block, isAlone = false): MenuLine[] {
    const selection = isAlone ? undefined : this.sheets.flow.shown?.selection
    const rows = item && selection?.size ? selection.blocks : item ? [item] : []
    const about = rows.length && this.frame.selects ? itemsInputs(rows) : undefined
    const lines = menuOf(this.frame, this.sheets.toml, (press) => void this.press({ ...press, about }), { rows, isRoot: !this.sheets.flow.shown?.route })
    const { all = [], sort } = this.frame.columns ?? {}
    if (!sort || (!lines.length && this.table)) return lines
    return [...lines, ...all.map(({ key, title }) => ({ label: `Sort by ${title}`, isRare: true, icon: sort.key !== key ? 'arrow.up.arrow.down' : sort.isDown ? 'arrow.down' : 'arrow.up', run: () => void this.sheets.sortBy(key) }))]
  }

  /** Runs each command of `press` in turn, until one fails or the person leaves the spot. */
  async press(press: Press): Promise<void> {
    const { block, fallback } = press
    const commands = values(block, 'action')
    const given = inputsOf(press)
    for (const [index, text] of (commands.length ? commands : [fallback]).entries()) {
      if (index && !this.sheets.flow.shown) return
      const command = commandOf(text)
      if (command.does === 'nothing') return this.page.toasts.show({ words: `${labelOf(block)} works only in the Mac app.`, isBad: true })
      if (command.does === 'back') this.sheets.pop(command.toRoot)
      else if (command.does === 'push') {
        await this.sheets.enter(new Sheet({ route: filled(command.route, press.item), title: command.title ?? labelOf(block), query: command.query ?? '' }), command.replaces)
      } else if (!(await this.act(command.action, given, { block, about: aboutOf(press), next: index === commands.length - 1 || !commands.length ? press.next : undefined }))) return
    }
  }

  /** Runs an action, and shows what it answers; whether it was done. A press while another runs does nothing. */
  private async act(action: string, inputs: Inputs, { block, about, next }: { block?: Block; about?: Inputs; next?: () => void }): Promise<boolean> {
    const from = this.sheets.flow.shown
    if (this.page.isBusy || !from) return false
    const declared = this.sheets.toml?.actions[action]
    const confirm = (block && value(block, 'confirm')) ?? declared?.confirm
    let isDone = false
    let goesOn = false
    const waits = (block && value(block, 'wait')) ?? 'Working…'
    this.page.draw({ isBusy: true, waits: confirm ? undefined : waits, menu: undefined })
    try {
      if (confirm && !(await this.page.toasts.waits(confirm))) return false
      if (confirm) this.page.draw({ waits })
      await this.page.remote.confirm(this.id)
      const answer = await this.page.remote.call(this.id, action, { ...inputs, ...(from.route ? { 'openspot.route': from.route } : {}) })
      isDone = answer.kind !== 'error'
      if (isDone) {
        this.page.kept.forget()
        this.page.acted(this.id)
      }
      if (this.sheets.flow.shown !== from) return isDone
      const isTaken = await this.take(answer, from, declared?.title ?? (block ? labelOf(block) : action), { about, next })
      goesOn = isTaken && answer.kind !== 'form'
      return isTaken
    } catch (error) {
      this.page.toasts.show({ words: messageOf(error), isBad: true })
      return false
    } finally {
      if (!isDone) this.page.fields.restore()
      this.page.draw({ isBusy: false, waits: undefined })
      if (goesOn) next?.()
    }
  }

  private async take(answer: Answer, from: Sheet, title: string, { about, next }: { about?: Inputs; next?: () => void }): Promise<boolean> {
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
      if (isForm) Object.assign(from, { frame: new Frame(answer.text), typed: {}, files: undefined, error: undefined })
      else this.sheets.push(new Sheet({ route: from.route, title, frame: new Frame(answer.text), about, next }))
      this.page.draw()
      this.page.root.querySelector<HTMLElement>(`.w-form :is([data-field], [data-file], .w-button)${USABLE}`)?.focus()
      return true
    }
    const acted = [about?.['openspot.items'] ?? []].flat().map(String)
    if (isForm) this.sheets.pop()
    this.sheets.flow.shown?.selection.drop(acted)
    if (answer.kind === 'frame') {
      const shown = this.sheets.flow.shown
      if (shown) {
        shown.asks.next()
        shown.frame = new Frame(answer.text)
      }
      this.page.draw()
    } else await this.sheets.show()
    if (isForm && answer.kind !== 'frame') this.page.toasts.show({ words: `${title}: done.` })
    return true
  }

  async submit(form: HTMLFormElement): Promise<void> {
    const { shown: sheet } = this.sheets.flow
    const action = form.dataset.form
    if (!sheet || action === undefined || this.page.isBusy) return
    const lacking = this.page.fields.lackingOf(form)
    if (lacking) {
      sheet.error = `${lacking.getAttribute('aria-label')}: ${lacking.validationMessage}`
      this.page.draw()
      this.page.motion.shake()
      return lacking.focus()
    }
    if (!(await this.hasFiles(sheet, form))) return
    await this.act(action, { ...sheet.about, ...this.page.fields.inputsOf(form), ...sheet.files?.inputs }, { block: this.frame.tree.root, about: sheet.about, next: sheet.next })
  }

  /** Adds `files` to the field `name` of the shown form, and starts to send them. */
  addFiles(name: string, files: File[]): void {
    const { shown: sheet } = this.sheets.flow
    const action = sheet?.frame?.isForm && sheet.frame.tree.root?.fields[0].value
    const block = this.frame.tree.nodes.get(name)?.block
    if (!sheet || !action || !block) return
    sheet.error = undefined
    sheet.files ??= new AddedFiles((field, file) => this.page.remote.link(this.id, action, field, file), () => this.page.drawSoon(), () => this.sheets.flow.sheets.includes(sheet), send)
    sheet.files.add(name, files, filesTaken(block) === 'many')
  }

  /** Whether the form of `sheet` has each file that it needs, all of them sent; it waits for those on their way. */
  private async hasFiles(sheet: Sheet, form: HTMLFormElement): Promise<boolean> {
    if (this.isWaiting || this.lacksFile(sheet, form)) return false
    if (!sheet.files?.coming.length) return true
    this.isWaiting = true
    this.page.draw({ waits: 'Sending…' })
    await sheet.files.settled()
    this.isWaiting = false
    this.page.draw({ waits: undefined })
    return this.sheets.flow.shown === sheet && !this.lacksFile(sheet, form)
  }

  /** Whether the form of `sheet` needs a file that nobody added, or has one that failed, which it then says. */
  private lacksFile(sheet: Sheet, form: HTMLFormElement): boolean {
    const { files } = sheet
    const lacking = [...this.frame.tree.nodes.values()].find(({ block, id: name }) => filesTaken(block) && value(block, 'required') === 'true' && !files?.has(name))
    if (!lacking && !files?.failed) return false
    sheet.error = lacking ? `${labelOf(lacking.block)}: Choose a file.` : `${files?.failed?.name} was not sent. Try again, or remove it.`
    this.page.draw()
    this.page.motion.shake()
    if (lacking) form.querySelector<HTMLElement>(`[data-file="${CSS.escape(lacking.id)}"]`)?.focus()
    return true
  }

  /** Keeps what a person typed in `control`, and runs its action when it stands outside a form. */
  changed(control: HTMLInputElement): void {
    const { shown: sheet } = this.sheets.flow
    const name = control.dataset.field
    if (!sheet || name === undefined) return
    const now = this.page.fields.valueOf(control)
    sheet.typed[name] = [now].flat()
    if (control.closest('form')) return
    const block = this.frame.tree.nodes.get(name)?.block
    if (!block || (!value(block, 'action') && !this.sheets.toml?.actions[name])) return
    void this.press({ block, fallback: name, inputs: { 'openspot.value': now } })
  }

  /** Remembers that a person is on the row or the button `name`. */
  chose(name?: string): void {
    const { shown } = this.sheets.flow
    if (shown && name !== undefined) shown.chosen = name
  }

  get chosen(): string | undefined {
    return this.sheets.flow.shown?.chosen
  }

  /** The row that a person acts on while they type in the search: the first that shows. */
  get firstRow(): HTMLElement | undefined {
    return this.page.root.querySelector<HTMLElement>('.w-sheet .w-body .w-row') ?? undefined
  }

  /** The row that a person last had, or else the first of those selected. */
  get chosenRow(): HTMLElement | undefined {
    const name = this.chosen ?? [...(this.selected ?? [])][0]
    return name === undefined ? undefined : this.page.root.querySelector<HTMLElement>(`.w-sheet .w-row > [data-press="${CSS.escape(name)}"]`) ?? undefined
  }

  /** Selects the row `name` or takes it out, or only selects it when it `adds`; whether it's a row that can be. */
  select(name: string, { adds = false } = {}): boolean {
    const row = this.frame.selectable.find((block) => id(block) === name)
    const selection = this.sheets.flow.shown?.selection
    if (!row || !selection) return false
    if (adds) selection.add([row])
    else selection.turn(row)
    this.page.draw()
    return true
  }

  /** Selects every row that shows; whether the list takes a selection. */
  selectAll(): boolean {
    const { shown } = this.sheets.flow
    if (!shown || !this.frame.selects) return false
    shown.selection.add(this.frame.selectable.filter((block) => this.sheets.findsRows || finds(block, shown.query)))
    this.page.draw()
    return true
  }

  /** Takes every row out of the selection; whether there was one. */
  unselect(): boolean {
    if (!this.sheets.flow.shown?.selection.clear()) return false
    this.page.draw()
    return true
  }

  /** Presses the row or the part `name`; on a list that takes a selection, a row is selected. */
  pressed(name: string): void {
    this.chose(name)
    const block = this.frame.find(name)
    if (!block || this.select(name)) return
    const isButton = block.fields[0].key === 'button'
    void this.press({ block, item: isButton ? undefined : block, fallback: isButton ? name : 'press' })
  }

  /** Presses the button that takes ⌘↩, if there is one. */
  confirm(): void {
    const main = [...this.frame.tree.nodes.values()].find((node) => node.kind === 'button' && value(node.block, 'shortcut') === 'cmd+return')
    if (main) this.pressed(main.id)
  }
}
