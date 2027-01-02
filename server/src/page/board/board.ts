import { SIZES, type Size } from '../../frame/html/card.ts'
import type { Arrow } from '../acts/arrow.ts'
import { kept } from '../kept.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import type { RemoteSpots } from '../remote-spots.ts'
import { Selection } from '../selection.ts'
import { PHONE, SHEET, SIDE_LIST } from '../sizes.ts'
import { Arrangement } from './arrangement.ts'
import { cellsOf, columnsFor, Grid, MARGIN, type Placement, rowsOf, widthOf } from './grid.ts'
import { type Held, laidBy, pulled } from './held.ts'
import { LiveCards } from './live-cards.ts'
import type { SideList } from '../side-list/side-list.ts'
import type { BoardState } from './view.ts'

const KEPT = 'openspot.board'

/** The board of a person in this browser: the spots of the server and of the page as live cards, and how the person arranged them. */
export class Board {
  /** The list that stands beside the board. */
  side?: SideList
  /** Whether the key that arranges is down. */
  isKeyDown = false
  spots: RemoteSpot[] = []
  /** Whether the server lets the person run none. */
  isEmpty = true
  private readonly selection = new Selection()
  private arrangement = new Arrangement()
  private before: Arrangement[] = []
  private name = KEPT
  private held?: Held
  private laid: Placement[] = []
  /** What the cards show. */
  readonly cards: LiveCards
  private readonly remote: RemoteSpots
  private readonly draw: () => void

  /** `drawSoon` draws the answers of the spots, which come one by one. */
  constructor(remote: RemoteSpots, draw: () => void, drawSoon: () => void) {
    this.remote = remote
    this.cards = new LiveCards(remote, drawSoon)
    this.draw = draw
  }

  /** Reads which spots the person may run, and the board they made of them here. */
  async load(): Promise<void> {
    const served = await this.remote.list()
    this.isEmpty = !served.length
    this.spots = [...served, ...this.remote.own.map(({ spot }) => spot)]
    this.name = `${KEPT}.${this.remote.person}`
    this.arrangement = Arrangement.read(kept.read(this.name))
    this.before = []
    this.selection.choose()
    this.cards.start(this.shown)
  }

  get isEditing(): boolean {
    return this.side === 'edit'
  }

  get isArranging(): boolean {
    return this.isEditing || this.isKeyDown || this.held !== undefined
  }

  get isHolding(): boolean {
    return this.held !== undefined
  }

  get placed(): Placement[] {
    return this.held ? this.laid : this.base
  }

  get chosen(): string | undefined {
    return this.selection.of([...this.placed].sort((one, other) => one.row - other.row || one.column - other.column).map(({ id }) => id))
  }

  choose(id: string): void {
    this.selection.choose(id)
    this.draw()
  }

  state(now: number): BoardState {
    const { spots, cards: { faces }, grid, zoom, placed, held, isArranging, side, chosen } = this
    return { spots, faces, grid, zoom, rows: this.rows, placed, held, chosen, isArranging, side, canUndo: this.before.length > 0, isChanged: !this.arrangement.isEmpty, now }
  }

  /** The spots that are not hidden. */
  private get shown(): string[] {
    return this.spots.map(({ id }) => id).filter((id) => !this.arrangement.hides(id))
  }

  /** Asks the shown spots for their cards again when these are old. */
  refresh(): void {
    this.cards.refresh(this.shown)
  }

  /** The size of the spot `id` on the board, or the one it would have there. */
  sizeOf(id: string): Size {
    return this.placed.find((one) => one.id === id)?.size ?? this.spots.find((spot) => spot.id === id)?.sizes[0] ?? 'strip'
  }

  hide(id: string): void {
    this.change(this.arrangement.hide(id))
  }

  show(id: string): void {
    this.change(this.arrangement.show(id))
    void this.cards.ask(id)
  }

  reset(): void {
    const { arrangement } = this
    this.change(new Arrangement())
    for (const { id } of this.spots) if (arrangement.hides(id)) void this.cards.ask(id)
  }

  /** Takes back the last change; whether there was one. */
  undo(): boolean {
    const last = this.before.pop()
    if (last) this.keep(last)
    return last !== undefined
  }

  /** Takes hold of the card `id`, to move it or to resize it. */
  take(id: string, isResize: boolean): void {
    const { placed } = this
    const from = placed.find((one) => one.id === id)
    const spot = this.spots.find((one) => one.id === id)
    if (!from || !spot) return
    this.laid = placed
    this.held = { id, spot, from, by: { x: 0, y: 0 }, isResize }
    this.draw()
  }

  /** Moves the held card, or its corner, to `x` and `y` points of the window from where it was taken; whether another place shows. */
  drag(x: number, y: number): boolean {
    const { held, laid } = this
    if (!held) return false
    held.by = { x: x / this.zoom, y: y / this.zoom }
    this.laid = laidBy(held, this.grid, this.base)
    return JSON.stringify(laid) !== JSON.stringify(this.laid)
  }

  /** How the held card looks under the pointer. */
  get pulled(): Record<string, string> {
    return this.held ? pulled(this.held) : {}
  }

  /** Lets go of the held card: where it is, or where it was when `isUndone`. */
  drop(isUndone = false): void {
    const { held, laid } = this
    this.held = undefined
    if (!held) return
    const from = this.placed
    if (isUndone || JSON.stringify(from) === JSON.stringify(laid)) this.draw()
    else this.lay(held.id, laid)
  }

  /** Goes from the chosen card to the one beside it, or past the last to the first, or moves the card there while `isMove`. */
  step({ dx, dy, isMove }: Arrow): void {
    const { chosen, placed } = this
    if (chosen === undefined) return
    if (!isMove || !this.isArranging) {
      this.choose(this.grid.next(chosen, { dx, dy }, placed) ?? chosen)
      return
    }
    this.selection.choose(chosen)
    const at = placed.find((one) => one.id === chosen)
    if (!at || at.row + dy < 0) return
    const laid = this.grid.moved(chosen, { row: at.row + dy, column: at.column + dx }, at.size, placed)
    if (JSON.stringify(laid) !== JSON.stringify(placed)) this.lay(chosen, laid)
  }

  /** The rows that show: while the person arranges, with room under the last for the card they move, which stays as it is until they let go. */
  private get rows(): number {
    const { held, placed, base, isArranging } = this
    if (!isArranging) return rowsOf(placed)
    return Math.max(rowsOf(base) + (held && !held.isResize ? SIZES[held.from.size][1] : 1), rowsOf(placed))
  }

  private get columns(): number {
    return columnsFor(innerWidth, cellsOf(this.spots.map(({ sizes }) => sizes[0])))
  }

  /** The grid of the board; the columns of a phone share the width that its search and its sheets have. */
  private get grid(): Grid {
    const { columns } = this
    if (innerWidth > PHONE) return new Grid(columns)
    const gaps = widthOf(columns, 0)
    return new Grid(columns, (Math.min(innerWidth - 2 * MARGIN, Math.max(SHEET, widthOf(columns))) - gaps) / columns)
  }

  private get zoom(): number {
    if (innerWidth <= PHONE) return 1
    const room = innerWidth - 2 * MARGIN - (this.side ? SIDE_LIST : 0)
    return Math.min(1, room / widthOf(this.columns))
  }

  private get base(): Placement[] {
    return this.arrangement.place(this.spots, this.columns)
  }

  private lay(id: string, laid: Placement[]): void {
    const size = laid.find((one) => one.id === id)?.size
    const was = this.base.find((one) => one.id === id)?.size
    this.change((size && size !== was ? this.arrangement.sized(id, size) : this.arrangement).placed(this.columns, laid))
  }

  private change(next: Arrangement): void {
    this.before.push(this.arrangement)
    this.keep(next)
  }

  private keep(next: Arrangement): void {
    this.arrangement = next
    kept.write(this.name, next.isEmpty ? undefined : next.text)
    this.draw()
  }
}
