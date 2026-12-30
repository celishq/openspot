import type { Answer } from '../../frame/answer.ts'
import { id as nameOf } from '../../frame/blocks.ts'
import { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { SheetStep } from '../motion/sheet-step.ts'
import { Latest } from '../latest.ts'
import { messageOf } from '../message.ts'
import { soon } from '../soon.ts'
import { actionsSheet, titled } from './actions.ts'
import { Flow } from './flow.ts'
import type { Surroundings } from './open-spot.ts'
import type { End, Sheet } from './sheet.ts'

/** How old a sheet is when it's asked for again, in milliseconds, and how many rows it shows before it can be searched. */
const STALE = 5000
const LONG_LIST = 7

/** How long a press waits for the sheet it opens before that shows with nothing on it, in milliseconds. */
const SOON = 150

/** How long a person stops typing before the spot is asked, in milliseconds. */
const TYPING = 150

/** How many times an answer to a sheet that a person scrolled asks for the rows after its first ones. */
const REFILLS = 10

const TEXT_EVENT = 'openspot.sheet.text'
const MORE_EVENT = 'openspot.sheet.more'
const EMPTY = new Frame('')

/** The sheets of the open spot `id`: how a person goes from one to another, and what the spot says that each one shows. */
export class Sheets {
  private readonly page: Surroundings
  private readonly id: string
  readonly flow = new Flow()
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
    this.flow.clear()
  }

  /** The frame of the shown sheet, or an empty one until it comes. */
  get frame(): Frame {
    return this.flow.shown?.frame ?? EMPTY
  }

  /** Whether the shown sheet can be searched. */
  get searches(): boolean {
    return this.flow.shown !== undefined && (this.frame.tree.rows.length > LONG_LIST || this.flow.shown.query !== '' || this.hearsText || this.frame.searches)
  }

  /** How the rows of the shown sheet go on, once the next ones were asked for. */
  get end(): End | undefined {
    const { shown } = this.flow
    return shown?.end?.of === shown?.frame ? shown?.end : undefined
  }

  /** Whether the spot can have more rows for the shown sheet, and wasn't asked for them yet. */
  get hasMore(): boolean {
    return this.loadsMore && !this.end && !this.frame.isForm && this.frame.tree.rows.length > 0 && (!this.flow.shown?.query || this.hearsText)
  }

  private get loadsMore(): boolean {
    return this.toml?.hears.includes(MORE_EVENT) === true
  }

  /** Whether the spot itself finds the rows for what a person types. */
  get hearsText(): boolean {
    return this.toml?.hears.includes(TEXT_EVENT) === true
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
    const isFirst = !this.flow.shown
    const show = () => {
      this.flow.push(sheet, replaces)
      this.page.draw({ menu: undefined })
    }
    if (isFirst || replaces) show()
    else this.page.motion.step('push', show)
    if (isFirst) this.page.grows()
  }

  /** Drops the shown sheet, or every one over the first. */
  pop(toRoot = false): void {
    this.move(() => this.flow.pop(toRoot), 'pop')
  }

  /** Goes `by` sheets forward, or back, and keeps the one it leaves. */
  turn(by: number): void {
    if (!this.page.isBusy && this.move(() => this.flow.turn(by), by < 0 ? 'back' : 'forward')) this.renew()
  }

  /** Changes the shown sheet by `step`; whether there was another. */
  private move(step: () => boolean, turn: SheetStep): boolean {
    const from = this.flow.shown
    let isDone = false
    this.moves.next()
    this.page.motion.step(turn, () => {
      isDone = step()
      if (isDone) this.page.draw({ menu: undefined })
    })
    return isDone && this.flow.shown !== from
  }

  /** Asks for the shown sheet again, but not for a form, which a person may be filling in. */
  private renew(): void {
    if (!this.frame.isForm) void this.show()
  }

  /** What the spot says that `sheet` shows now: what it finds for the text of its search, or what `show` prints. */
  private async ask({ query, route }: Sheet): Promise<Answer> {
    if (query && !this.toml) await this.reading.catch(() => undefined)
    if (query && this.hearsText) return this.page.remote.call(this.id, TEXT_EVENT, { 'openspot.value': query, 'openspot.route': route })
    return this.page.remote.call(this.id, 'show', { 'openspot.event': 'openspot.sheet.open', 'openspot.route': route, ...(query ? { 'openspot.query': query } : {}) })
  }

  /** `frame` of `sheet` with the rows that come after its last one, or itself when there are none; throws why they didn't come. */
  private async followed({ query, route }: Sheet, frame: Frame): Promise<Frame> {
    const last = frame.tree.rows.at(-1)
    if (!last) return frame
    const answer = await this.page.remote.call(this.id, MORE_EVENT, { 'openspot.after': nameOf(last.block), 'openspot.route': route, ...(query ? { 'openspot.value': query } : {}) })
    if (answer.kind === 'error') throw new Error(answer.text)
    const next = answer.kind === 'frame' ? frame.followed(answer.text) : frame
    return next.tree.rows.length > frame.tree.rows.length ? next : frame
  }

  /** `frame` with as many rows as `sheet` shows now, as far as `REFILLS` goes, so a person who scrolled keeps their place. */
  private async refilled(sheet: Sheet, frame: Frame): Promise<Frame> {
    const count = sheet.frame?.tree.rows.length ?? 0
    let filled = frame
    for (let asked = 0; this.loadsMore && asked < REFILLS && filled.tree.rows.length < count; asked++) {
      const next = await this.followed(sheet, filled).catch(() => filled)
      if (next === filled) break
      filled = next
    }
    return filled
  }

  /** Adds the next rows to the shown sheet, unless they were asked for; `again` asks once more after they didn't come. */
  async more(again = false): Promise<void> {
    const { shown: sheet } = this.flow
    if (again && sheet && this.end?.error) sheet.end = undefined
    if (!sheet?.frame || !this.hasMore) return
    const { frame } = sheet
    const coming: End = { of: frame, isComing: true }
    const draw = () => sheet === this.flow.shown && this.page.motion.cut(() => this.page.draw())
    sheet.end = coming
    draw()
    const next = await this.followed(sheet, frame).catch(messageOf)
    if (sheet.end !== coming || sheet.frame !== frame) return
    if (typeof next === 'string') sheet.end = { of: frame, error: next }
    else {
      sheet.frame = next
      sheet.end = next === frame ? { of: frame } : undefined
    }
    draw()
  }

  /** Draws `sheet` again from what the spot says now, with as many rows as it shows, or with the first ones of a new search when it `isNew`. */
  async show(sheet = this.flow.shown, isNew = false): Promise<void> {
    if (!sheet) return
    const isNewest = sheet.asks.next()
    const [answer, fault] = await Promise.all([
      this.ask(sheet),
      this.toml ? undefined : this.reading.then(() => undefined, messageOf),
    ])
    if (!isNewest()) return
    this.shownAt = Date.now()
    sheet.error = undefined
    if (fault) sheet.error = fault
    else if (answer.kind === 'error') {
      if (sheet.frame === undefined) sheet.error = answer.text
      else if (sheet === this.flow.shown) this.page.toasts.show({ words: answer.text, isBad: true, link: answer.link })
    } else {
      const isEmpty = answer.kind === 'nothing'
      const frame = isEmpty && !sheet.query && !sheet.route && this.toml && titled(this.toml).length ? actionsSheet(this.toml) : new Frame(isEmpty ? 'frame=\n' : answer.text)
      this.page.kept.keep(this.id, { ...sheet, frame })
      const filled = isNew ? frame : await this.refilled(sheet, frame)
      if (!isNewest()) return
      sheet.frame = filled
    }
    if (sheet !== this.flow.shown) return
    if (!isNew) return this.page.draw()
    this.page.root.querySelector('.w-sheet .w-body')?.scrollTo({ top: 0 })
    this.page.motion.cut(() => this.page.draw())
  }

  back(): void {
    this.pop()
    this.renew()
  }

  /** Asks for the shown sheet again when it's old, but not for a form, which a person may be filling in. */
  refresh(): void {
    if (Date.now() - this.shownAt > STALE && this.flow.shown?.frame && !this.frame.isForm && !this.page.isBusy) void this.show()
  }

  /** Shows what `query` leaves of the shown sheet at once, with no motion, so it keeps up with a person who types. A spot that finds the rows itself is asked once they stop, and the rows stay until it answers. */
  async search(query: string): Promise<void> {
    const { shown: sheet } = this.flow
    if (!sheet) return
    sheet.query = query
    if (!this.hearsText) return this.page.motion.cut(() => this.page.draw())
    const isLast = sheet.asks.next()
    if (sheet.frame) sheet.end = { of: sheet.frame }
    await new Promise((resolve) => setTimeout(resolve, TYPING))
    if (isLast() && sheet === this.flow.shown) await this.show(sheet, true)
  }
}
