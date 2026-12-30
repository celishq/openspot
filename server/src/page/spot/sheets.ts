import { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { Turn } from '../drawing/sheet-turn.ts'
import { Latest } from '../latest.ts'
import { messageOf } from '../message.ts'
import { soon } from '../soon.ts'
import { actionsSheet, titled } from './actions.ts'
import type { Surroundings } from './open-spot.ts'
import type { Sheet } from './opened.ts'
import { Stack } from './stack.ts'

/** How old a sheet is when it's asked for again, in milliseconds, and how many rows it shows before it can be searched. */
const STALE = 5000
const LONG_LIST = 7

/** How long a press waits for the sheet it opens before that shows with nothing on it, in milliseconds. */
const SOON = 150

const TEXT_EVENT = 'openspot.sheet.text'
const EMPTY = new Frame('')

/** The sheets of the open spot `id`: how a person goes from one to another, and what the spot says that each one shows. */
export class Sheets {
  private readonly page: Surroundings
  private readonly id: string
  private readonly stack = new Stack()
  /** What the spot says of itself, once it's read. */
  toml?: SpotToml
  private readonly reading: Promise<void>
  private shownAt = 0
  /** The moves of the person from sheet to sheet, so one that they left behind never shows. */
  private readonly moves = new Latest()

  constructor(page: Surroundings, id: string) {
    this.page = page
    this.id = id
    this.toml = page.remote.tomls.get(id)
    this.reading = this.read()
    this.reading.catch(() => undefined)
  }

  private async read(): Promise<void> {
    this.toml = await this.page.remote.toml(this.id)
  }

  /** Drops them all, so nothing that still runs shows. */
  clear(): void {
    this.moves.next()
    this.stack.clear()
  }

  get all(): Sheet[] {
    return this.stack.sheets
  }

  /** The place of the shown sheet among them. */
  get at(): number {
    return this.stack.at
  }

  get shown(): Sheet | undefined {
    return this.stack.shown
  }

  /** The frame of the shown sheet, or an empty one until it comes. */
  get frame(): Frame {
    return this.shown?.frame ?? EMPTY
  }

  /** Whether the shown sheet can be searched. */
  get searches(): boolean {
    return this.shown !== undefined && (this.frame.tree.rows.length > LONG_LIST || this.shown.query !== '' || this.hearsText || this.frame.searches)
  }

  private get hearsText(): boolean {
    return this.toml?.hears.includes(TEXT_EVENT) === true
  }

  /** A new sheet, not among them yet. */
  make(given: Partial<Sheet> & { route: string }): Sheet {
    return this.stack.make(given)
  }

  /** Shows `sheet` as it last was, or once its answer is there; one that takes longer shows with nothing on it first. */
  async enter(sheet: Sheet, replaces = false): Promise<void> {
    const isWanted = this.moves.next()
    sheet.frame = this.page.kept.of(this.id, sheet)
    const work = this.show(sheet)
    if (!sheet.frame) await soon(work, SOON)
    if (!isWanted()) return
    this.push(sheet, replaces)
    await work
  }

  push(sheet: Sheet, replaces = false): void {
    const isFirst = !this.shown
    const show = () => {
      this.stack.push(sheet, replaces)
      this.page.draw({ menu: undefined })
    }
    if (isFirst || replaces) show()
    else this.page.motion.turn('push', show)
    if (isFirst) this.page.grows()
  }

  /** Drops the shown sheet, or every one over the first. */
  pop(toRoot = false): void {
    this.move(() => this.stack.pop(toRoot), 'pop')
  }

  /** Goes `by` sheets forward, or back, and keeps the one it leaves. */
  turn(by: number): void {
    if (!this.page.isBusy && this.move(() => this.stack.turn(by), by < 0 ? 'back' : 'forward')) this.renew()
  }

  /** Changes the shown sheet by `step`; whether there was another. */
  private move(step: () => boolean, turn: Turn): boolean {
    const from = this.shown
    let isDone = false
    this.moves.next()
    this.page.motion.turn(turn, () => {
      isDone = step()
      if (isDone) this.page.draw({ menu: undefined })
    })
    return isDone && this.shown !== from
  }

  /** Asks for the shown sheet again, but not for a form, which a person may be filling in. */
  private renew(): void {
    if (!this.frame.isForm) void this.show()
  }

  /** Draws `sheet` again from what `show` says now. */
  async show(sheet = this.shown): Promise<void> {
    if (!sheet) return
    const isNewest = sheet.asks.next()
    const [answer, fault] = await Promise.all([
      this.page.remote.call(this.id, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': sheet.route, ...(sheet.query ? { 'openspot.query': sheet.query } : {}) }),
      this.toml ? undefined : this.reading.then(() => undefined, messageOf),
    ])
    if (sheet === this.shown) await this.page.motion.rests()
    if (!isNewest()) return
    this.shownAt = Date.now()
    sheet.error = undefined
    if (fault) sheet.error = fault
    else if (answer.kind === 'error') {
      if (sheet.frame === undefined) sheet.error = answer.text
      else if (sheet === this.shown) this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
    } else if (answer.kind === 'nothing') sheet.frame = !sheet.route && this.toml && titled(this.toml).length ? actionsSheet(this.toml) : new Frame('frame=\n')
    else sheet.frame = new Frame(answer.text)
    if (answer.kind !== 'error') this.page.kept.keep(this.id, sheet)
    if (sheet === this.shown) this.page.draw()
  }

  back(): void {
    this.pop()
    this.renew()
  }

  /** Asks for the shown sheet again when it's old, but not for a form, which a person may be filling in. */
  refresh(): void {
    if (Date.now() - this.shownAt > STALE && this.shown?.frame && !this.frame.isForm && !this.page.isBusy) void this.show()
  }

  async search(query: string): Promise<void> {
    const { shown: sheet } = this
    if (!sheet) return
    sheet.query = query
    if (!this.hearsText) return this.page.draw()
    const answer = await this.page.remote.call(this.id, TEXT_EVENT, { 'openspot.value': query, 'openspot.route': sheet.route })
    if (sheet.query !== query) return
    if (answer.kind === 'frame') sheet.frame = new Frame(answer.text)
    this.page.draw()
  }
}
