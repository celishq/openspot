import { guestOf } from '../../borrowed/guest-route.ts'
import type { Answer } from '../../frame/answer.ts'
import { Frame } from '../../frame/frame.ts'
import { MORE_EVENT, PARTS, type SpotToml, TEXT_EVENT } from '../../spots/spot-toml.ts'
import type { SheetStep } from '../motion/sheet-step.ts'
import { Latest } from '../latest.ts'
import { messageOf } from '../message.ts'
import { soon } from '../soon.ts'
import { actionsSheet, titled } from './actions.ts'
import { Flow } from './flow.ts'
import type { Surroundings } from './open-spot.ts'
import { LongList, type NextRows } from './long-list.ts'
import type { Sheet } from './sheet.ts'

/** How old a sheet is when it's asked for again, in milliseconds, and how many rows it shows before it can be searched. */
const STALE = 5000
const LONG_LIST = 7

/** How long a press waits for the sheet it opens before that shows with nothing on it, in milliseconds. */
const SOON = 150

/** How long a person stops typing before the spot is asked, in milliseconds. */
const TYPING = 150

/** How long the next rows take before the list says that they are coming, in milliseconds. */
const SLOW = 300

const EMPTY = new Frame('')

/** Why a spot had nothing to show. */
type Fault = Extract<Answer, { kind: 'error' }>

/** The sheets of the open spot `id`: how a person goes from one to another, and what the spot says that each one shows. */
export class Sheets {
  private readonly page: Surroundings
  private readonly id: string
  readonly flow = new Flow()
  /** What the spot says of itself, once it's read. */
  toml?: SpotToml
  private readonly reading: Promise<void>
  private shownAt = 0
  private readonly told = new Set<string>()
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

  /** What the spot that the sheet `route` belongs to says of itself, once it's read: this one, or another that it opens in its place. */
  private tomlOf(route = this.flow.shown?.route ?? ''): SpotToml | undefined {
    const guest = guestOf(route)
    return guest ? this.page.remote.tomls.get(guest.name) : this.toml
  }

  /** Waits until `tomlOf` the sheet `route` is there, or can't be read. */
  private async knows(route: string): Promise<void> {
    if (this.tomlOf(route)) return
    const guest = guestOf(route)
    await (guest ? this.page.remote.toml(guest.name) : this.reading).catch(() => undefined)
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
    return this.flow.shown !== undefined && (this.frame.tree.rows.length > LONG_LIST || this.flow.shown.query !== '' || this.findsRows || this.frame.searches)
  }

  /** Whether the spot can have more rows for the shown sheet, and wasn't asked for them yet. */
  get hasMore(): boolean {
    const { shown } = this.flow
    return this.tomlOf()?.loadsMore === true && shown?.list?.goesOn === true && !shown.sorting.isWaiting && (!shown.query || this.findsRows)
  }

  /** Whether the spot itself finds the rows for what a person types. */
  get findsRows(): boolean {
    return this.tomlOf()?.findsRows === true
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

  /** What the spot answers for the rows that `sheet` starts with: what it finds for the text of its search, or what `show` prints. */
  private async first({ route, query, inputs }: Sheet, soon: (answer: Answer) => void): Promise<Answer> {
    if (query) await this.knows(route)
    if (query && this.tomlOf(route)?.findsRows) return this.page.remote.call(this.id, TEXT_EVENT, { ...inputs, 'openspot.value': query })
    const isInParts = route.startsWith('~') || this.toml?.hears.includes(PARTS)
    return this.page.remote.call(this.id, 'show', { ...inputs, 'openspot.event': 'openspot.sheet.open', ...(isInParts ? { [PARTS]: 'true' } : {}), ...(query ? { 'openspot.query': query } : {}) }, isInParts ? soon : undefined)
  }

  /** What asks for the next rows of `sheet`, as it is searched and sorted now. */
  private next({ query, inputs }: Sheet): NextRows {
    return (after) => this.page.remote.call(this.id, MORE_EVENT, { ...inputs, 'openspot.after': after, ...(query ? { 'openspot.value': query } : {}) })
  }

  /** The list that `sheet` starts with now, or the answer that says why there is none. Nothing when it can't be drawn, or a newer ask took over. */
  private async started(sheet: Sheet, isNewest: () => boolean): Promise<LongList | Fault | undefined> {
    let isDone = false
    const soon = (answer: Answer) => void this.reading.then(() => !isDone && isNewest() && this.early(sheet, answer), () => undefined)
    const [answer, fault] = await Promise.all([
      this.first(sheet, soon),
      this.toml ? undefined : this.reading.then(() => undefined, messageOf),
      this.knows(sheet.route),
    ])
    isDone = true
    if (!isNewest()) return undefined
    this.shownAt = Date.now()
    sheet.error = fault
    if (fault) return undefined
    if (answer.kind === 'error') return answer
    const isEmpty = answer.kind === 'nothing'
    const frame = isEmpty && !sheet.query && !sheet.route && this.toml && titled(this.toml).length ? actionsSheet(this.toml) : new Frame(isEmpty ? 'frame=\n' : answer.text)
    this.page.kept.keep(this.id, { frame, query: sheet.query, route: sheet.route, isSorted: sheet.sorting.asked !== undefined })
    return new LongList(frame)
  }

  /** Draws `sheet` again from what the spot says now, with as many rows as it shows. */
  async show(sheet = this.flow.shown): Promise<void> {
    if (!sheet) return
    const isNewest = sheet.asks.next()
    const read = await this.started(sheet, isNewest)
    if (read instanceof LongList) {
      const list = this.tomlOf(sheet.route)?.loadsMore ? await read.filled(sheet.list, this.next(sheet)) : read
      if (isNewest()) this.take(list, sheet)
    } else if (isNewest()) this.fail(sheet, read)
    if (isNewest() && sheet === this.flow.shown) this.page.draw()
  }

  /** Shows what came of `sheet` before its slow parts, over what it shows by now. */
  private early(sheet: Sheet, { kind, text }: Answer): void {
    if (kind !== 'frame') return
    sheet.frame = sheet.frame?.refreshed(text) ?? new Frame(text)
    if (sheet === this.flow.shown) this.page.draw()
  }

  /** Shows `list` on `sheet`, whose selected rows follow it. */
  private take(list: LongList, sheet: Sheet): void {
    this.tell(list.frame)
    sheet.list = list
    sheet.sorting.land()
    const toml = this.tomlOf(sheet.route)
    const isAll = !(sheet.query && toml?.findsRows) && !(toml?.loadsMore && list.goesOn)
    sheet.selection.meet(list.frame.selectable, isAll)
  }

  /** Names each mistake of `frame` in the console, once, where its author looks. */
  private tell({ mistakes }: Frame): void {
    for (const mistake of mistakes) {
      if (!this.told.has(mistake)) console.warn(`${this.id}.spot: ${mistake}`)
      this.told.add(mistake)
    }
  }

  /** Keeps the rows that `sheet` shows and their order, and says why no others came: in a toast, or in place of the rows when it shows none for its text. */
  private fail(sheet: Sheet, fault?: Fault): void {
    sheet.sorting.fail(sheet.frame?.columns?.sort)
    if (!fault) return
    if (!sheet.list) sheet.error = fault.text
    else if (sheet.list.isOutdated) sheet.list.error = fault.text
    else if (sheet === this.flow.shown) this.page.toasts.show({ words: fault.text, isBad: true, link: fault.link })
  }

  /** Shows the rows of `sheet` for the text and the order that a person asked for, from the first one and with no motion, or why there are none. */
  private async restart(sheet: Sheet): Promise<void> {
    const isNewest = sheet.asks.next()
    const read = await this.started(sheet, isNewest)
    if (!isNewest()) return
    if (read instanceof LongList) this.take(read, sheet)
    else this.fail(sheet, read)
    if (sheet !== this.flow.shown) return
    if (read instanceof LongList || sheet.list?.isOutdated) this.page.root.querySelector('.w-sheet .w-body')?.scrollTo({ top: 0 })
    this.page.motion.cut(() => this.page.draw())
  }

  /** Adds the next rows to the shown sheet, unless they were asked for. */
  async more(): Promise<void> {
    const { shown: sheet } = this.flow
    if (!sheet?.list || !this.hasMore) return
    const { list } = sheet
    const draw = () => sheet === this.flow.shown && this.page.motion.cut(() => this.page.draw())
    const slow = setTimeout(() => {
      list.isSlow = true
      draw()
    }, SLOW)
    const next = await list.next(this.next(sheet))
    clearTimeout(slow)
    if (sheet.list !== list) return
    sheet.list = next
    draw()
  }

  /** Asks once more for the rows of the shown sheet that didn't come. */
  async retry(): Promise<void> {
    const { shown: sheet } = this.flow
    if (!sheet?.list?.error) return
    if (sheet.list.isOutdated) return this.restart(sheet)
    sheet.list.error = undefined
    return this.more()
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
    if (!this.findsRows) return this.page.motion.cut(() => this.page.draw())
    const isLast = sheet.asks.next()
    sheet.list = sheet.list?.outdated()
    await new Promise((resolve) => setTimeout(resolve, TYPING))
    if (isLast() && sheet === this.flow.shown) await this.restart(sheet)
  }

  /** Sorts the shown list by the column `key`, or the other way when it's sorted by that; its rows stay until the spot answers. */
  async sortBy(key: string): Promise<void> {
    const { shown: sheet } = this.flow
    const { columns } = this.frame
    if (!sheet || !columns?.sort) return
    sheet.sorting.ask(columns.sorted(key, sheet.sorting.asked))
    const work = this.restart(sheet)
    this.page.draw()
    await work
  }
}
