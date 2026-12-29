import { cardSize, type Size } from '../../frame/html/card.ts'
import { readFrame } from '../../frame/tree.ts'
import { Arrangement } from './arrangement.ts'
import type { BoardState, Held } from './board.ts'
import { cellsOf, columnsFor, Grid, MARGIN, type Placement, STEP, widthOf } from './grid.ts'
import { type Spot, spotOf } from './spot.ts'
import type { Drawn, RemoteSpots } from '../remote-spots.ts'

/** How old the cards are when they're asked for again, in milliseconds. */
const STALE = 30_000

/** The width of a window that is a phone's, the most its board is enlarged, and the room of the list that edits the board, in points. */
const PHONE = 700
const LARGEST = 1.3
const EDIT = 313

const KEPT = 'openspot.board'

/** What the browser keeps; nothing where a person forbids it. */
const kept = {
  read(name: string): string | null {
    try {
      return localStorage.getItem(name)
    } catch {
      return null
    }
  },
  write(name: string, text: string | undefined): void {
    try {
      if (text === undefined) localStorage.removeItem(name)
      else localStorage.setItem(name, text)
    } catch {}
  },
}

/** The board of a person in this browser: the spots of the server as live cards, and how the person arranged them. */
export class LiveBoard {
  isEditing = false
  /** Whether the key that arranges is down. */
  isKeyDown = false
  spots: Spot[] = []
  /** The card that a person went to with the arrows, if they did. */
  private picked?: string
  private faces: Record<string, Drawn> = {}
  private arrangement = new Arrangement()
  private before: Arrangement[] = []
  private name = KEPT
  private held?: Held
  private laid: Placement[] = []
  private askedAt = 0
  /** How many times each spot was asked for its card, so a late answer never takes the place of a newer one. */
  private asks: Record<string, number> = {}
  private readonly remote: RemoteSpots
  private readonly draw: () => void

  constructor(remote: RemoteSpots, draw: () => void) {
    this.remote = remote
    this.draw = draw
  }

  /** Reads which spots the person may run, and the board they made of them here. */
  async load(): Promise<void> {
    const { rows } = readFrame(await this.remote.list())
    this.spots = rows.map(({ block }) => spotOf(block))
    this.name = `${KEPT}.${this.remote.session?.key.pubkey ?? 'anyone'}`
    this.arrangement = Arrangement.read(kept.read(this.name))
    this.before = []
    this.picked = undefined
    this.faces = {}
    this.refresh(true)
  }

  get isArranging(): boolean {
    return this.isEditing || this.isKeyDown || this.held !== undefined
  }

  get isHolding(): boolean {
    return this.held !== undefined
  }

  /** Whether a card counts down. */
  get countsDown(): boolean {
    return Object.values(this.faces).some(({ frame }) => frame?.countsDown)
  }

  get placed(): Placement[] {
    return this.held ? this.laid : this.arrangement.place(this.spots, this.columns)
  }

  /** The card that Return opens: the one a person went to, else the first. */
  get chosen(): string | undefined {
    const { placed, picked } = this
    if (placed.some(({ id }) => id === picked)) return picked
    return [...placed].sort((one, other) => one.row - other.row || one.column - other.column)[0]?.id
  }

  choose(id: string): void {
    this.picked = id
    this.draw()
  }

  state(now: number): BoardState {
    const { spots, faces, columns, zoom, placed, held, isArranging, isEditing, chosen } = this
    return { spots, faces, columns, zoom, placed, held, chosen, isArranging, isEditing, canUndo: this.before.length > 0, isChanged: !this.arrangement.isEmpty, now }
  }

  /** Asks each shown spot for its card again when they are old, or when `isForced`. */
  refresh(isForced = false): void {
    if (!isForced && Date.now() - this.askedAt < STALE) return
    this.askedAt = Date.now()
    for (const { id } of this.spots) if (!this.arrangement.hides(id)) void this.ask(id)
  }

  /** Asks the spot `id` for its card, which keeps what it says until the answer. */
  async ask(id: string): Promise<void> {
    const { spots } = this
    const ask = (this.asks[id] ?? 0) + 1
    this.asks[id] = ask
    const face = await this.remote.drawn(id, 'show', { 'openspot.event': 'openspot.panel.open' })
    if (this.spots !== spots || this.asks[id] !== ask) return
    this.faces[id] = face
    this.draw()
  }

  /** What the card of the spot `id` shows. */
  faceOf(id: string): Drawn {
    return this.faces[id] ?? {}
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
    void this.ask(id)
  }

  reset(): void {
    const { arrangement } = this
    this.change(new Arrangement())
    for (const { id } of this.spots) if (arrangement.hides(id)) void this.ask(id)
  }

  undo(): void {
    const last = this.before.pop()
    if (last) this.keep(last)
  }

  /** Takes hold of the card `id`, to move it or to resize it. */
  take(id: string, isResize: boolean): void {
    const { placed } = this
    const from = placed.find((one) => one.id === id)
    if (!from) return
    this.laid = placed
    this.held = { id, from, by: { x: 0, y: 0 }, isResize }
    this.draw()
  }

  /** Moves the held card, or its corner, to `x` and `y` points of the window from where it was taken; whether another place shows. */
  drag(x: number, y: number): boolean {
    const { held, laid } = this
    if (!held) return false
    held.by = { x: x / this.zoom, y: y / this.zoom }
    this.laid = held.isResize ? this.resized(held) : this.moved(held)
    return JSON.stringify(laid) !== JSON.stringify(this.laid)
  }

  /** How far the held card is from its place, as a style says it. */
  get offset(): string | undefined {
    return this.held && !this.held.isResize ? `translate(${this.held.by.x}px, ${this.held.by.y}px)` : undefined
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

  /** Goes from the chosen card to the one beside it, or moves the card there while `isMove`. */
  step(dx: number, dy: number, isMove: boolean): void {
    const { chosen, placed } = this
    if (chosen === undefined) return
    if (!isMove || !this.isArranging) {
      this.choose(this.grid.beside(chosen, dx, dy, placed) ?? chosen)
      return
    }
    this.picked = chosen
    const at = placed.find((one) => one.id === chosen)
    if (!at || at.row + dy < 0) return
    const laid = this.grid.moved(chosen, { row: at.row + dy, column: at.column + dx }, at.size, placed)
    if (JSON.stringify(laid) !== JSON.stringify(placed)) this.lay(chosen, laid)
  }

  private get columns(): number {
    return columnsFor(innerWidth, cellsOf(this.spots.map(({ sizes }) => sizes[0])))
  }

  private get grid(): Grid {
    return new Grid(this.columns)
  }

  private get zoom(): number {
    const isPhone = innerWidth <= PHONE
    const room = innerWidth - 2 * MARGIN - (this.isEditing && !isPhone ? EDIT : 0)
    return Math.min(isPhone ? LARGEST : 1, room / widthOf(this.columns))
  }

  private get base(): Placement[] {
    return this.arrangement.place(this.spots, this.columns)
  }

  private moved({ id, from, by }: Held): Placement[] {
    const { grid, base } = this
    const cell = { row: Math.max(Math.round(from.row + by.y / STEP.y), 0), column: Math.min(Math.max(Math.round(from.column + by.x / STEP.x), 0), grid.columns - 1) }
    if (cell.row === from.row && cell.column === from.column) return base
    const sizes = this.spots.find((spot) => spot.id === id)?.sizes ?? []
    return grid.moved(id, cell, grid.fitting(from.size, cell, base.filter((one) => one.id !== id), sizes), base)
  }

  /** The places in the size whose corner is nearest to the one the person holds. */
  private resized({ id, from, by }: Held): Placement[] {
    const { base, grid } = this
    const corner = ({ row, column, size }: Placement) => ({ x: column * STEP.x + cardSize(size).width, y: row * STEP.y + cardSize(size).height })
    const start = corner(from)
    const sizes = this.spots.find((spot) => spot.id === id)?.sizes ?? []
    const choices = sizes.map((size) => (size === from.size ? base : grid.moved(id, from, size, base))).map((laid) => {
      const at = corner(laid.find((one) => one.id === id) ?? from)
      return { laid, far: Math.hypot(at.x - start.x - by.x, at.y - start.y - by.y) }
    })
    return choices.sort((one, other) => one.far - other.far)[0]?.laid ?? base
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
