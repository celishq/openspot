import { cardSize, SIZES, type Size } from '../../frame/html/card.ts'
import { CELL, lengthOf } from '../../frame/html/sizes.ts'

export interface Cell {
  row: number
  column: number
}

/** A card to place: at its cell when it has one, else at the first that is free. */
export interface Card {
  id: string
  size: Size
  cell?: Cell
}

/** Where a card lies on a board. */
export type Placement = Cell & { id: string; size: Size }

/** The columns that a board may have, and the rows that its cards fill before it gets wider. */
const WIDTHS = [4, 8, 12, 16]
const FILLED = 2

/** The room at each side of a board, in points. */
export const MARGIN = 16

const GAP = { x: lengthOf('column-gap'), y: lengthOf('row-gap') }

/** From one row to the next, in points. */
const ROW = CELL + GAP.y

const area = (size: Size) => SIZES[size][0] * SIZES[size][1]

/** The cells that cards of `sizes` cover. */
export const cellsOf = (sizes: Size[]) => sizes.reduce((sum, size) => sum + area(size), 0)

/** How wide `columns` of cells are, in points, each `cell` wide. */
export const widthOf = (columns: number, cell = CELL) => columns * (cell + GAP.x) - GAP.x
export const heightOf = (rows: number) => Math.max(rows * ROW - GAP.y, 0)

/** The columns of a board in a window `width` points wide, whose cards cover `cells`. */
export function columnsFor(width: number, cells: number): number {
  const fit = WIDTHS.filter((columns) => widthOf(columns) + 2 * MARGIN <= width)
  return fit.find((columns) => columns * FILLED >= cells) ?? fit.at(-1) ?? WIDTHS[0]
}

/** The rows that `placed` reach down to. */
export const rowsOf = (placed: Placement[]) => Math.max(0, ...placed.map(({ row, size }) => row + SIZES[size][1]))

const nameOf = (row: number, column: number) => `${row} ${column}`

/** The places of cards on a number of columns, by the rules of the app's panel; its rows never end. A column may be wider than in the app, and a row never is. */
export class Grid {
  readonly columns: number
  private readonly cell: number

  constructor(columns: number, cell = CELL) {
    this.columns = columns
    this.cell = cell
  }

  get width(): number {
    return widthOf(this.columns, this.cell)
  }

  /** Whether its cards are wider than they draw themselves. */
  get isStretched(): boolean {
    return this.cell !== CELL
  }

  /** The width and height of a card of `size` here, in points. */
  sizeOf(size: Size): { width: number; height: number } {
    return { width: widthOf(SIZES[size][0], this.cell), height: cardSize(size).height }
  }

  /** Where the corner of a cell is, in points. */
  cornerOf({ row, column }: Cell): { x: number; y: number } {
    return { x: column * (this.cell + GAP.x), y: row * ROW }
  }

  /** The cell whose corner is nearest to a place, in points. */
  cellAt({ x, y }: { x: number; y: number }): Cell {
    return this.inside({ row: Math.round(y / ROW), column: Math.round(x / (this.cell + GAP.x)) }, 'small')
  }

  /** Where each of `cards` lies: the one named `first`, then those with a cell in reading order, then the rest. */
  place(cards: Card[], first?: string): Placement[] {
    const taken = new Set<string>()
    const reading = ({ cell }: Card) => (cell ? cell.row * this.columns + cell.column : 0)
    const isHeld = ({ id, cell }: Card) => id !== first && cell !== undefined && cell.column < this.columns
    const lead = cards.filter(({ id }) => id === first).map((card) => ({ ...card, cell: card.cell && this.inside(card.cell, card.size) }))
    const held = cards.filter(isHeld).sort((one, other) => reading(one) - reading(other))
    const loose = cards.filter((card) => card.id !== first && !isHeld(card)).map((card) => ({ ...card, cell: undefined }))
    const placed = new Map<string, Placement>()
    for (const card of [...lead, ...held, ...loose]) {
      const cell = this.free(card.size, reading(card), taken)
      for (const name of this.covered(cell, card.size)) taken.add(name)
      placed.set(card.id, { id: card.id, size: card.size, ...cell })
    }
    return cards.flatMap(({ id }) => placed.get(id) ?? [])
  }

  /** The places once the card `id` lies at `cell` in `size`, and the cards it covers gave way. */
  moved(id: string, cell: Cell, size: Size, placed: Placement[]): Placement[] {
    return this.place(placed.map((one) => (one.id === id ? { id, size, cell } : { id: one.id, size: one.size, cell: { row: one.row, column: one.column } })), id)
  }

  /** The size that a card of `size` takes at `cell`: the largest of `sizes` that fits a hole too small for it, else its own. */
  fitting(size: Size, cell: Cell, others: Placement[], sizes: readonly Size[]): Size {
    const taken = new Set(others.flatMap((one) => this.covered(one, one.size)))
    if (this.fits(size, cell, taken) || !this.fits('small', cell, taken)) return size
    const [columns, rows] = SIZES[size]
    return sizes
      .filter((each) => SIZES[each][0] <= columns && SIZES[each][1] <= rows && this.fits(each, cell, taken))
      .sort((one, other) => area(other) - area(one) || SIZES[other][0] - SIZES[one][0])[0] ?? size
  }

  /** The cells of the first `rows` that no card covers. */
  freeCells(rows: number, placed: Placement[]): Cell[] {
    const taken = new Set(placed.flatMap((one) => this.covered(one, one.size)))
    return Array.from({ length: rows * this.columns }, (_, at) => this.cellOf(at)).filter(({ row, column }) => !taken.has(nameOf(row, column)))
  }

  /** The card nearest to `id` in a direction, if there is one. */
  beside(id: string, dx: number, dy: number, placed: Placement[]): string | undefined {
    const here = placed.find((one) => one.id === id)
    if (!here) return undefined
    const [side, place, along, across] = dy ? [1, 'row', dy, 'column'] as const : [0, 'column', dx, 'row'] as const
    const end = (one: Placement) => one[place] + SIZES[one.size][side]
    const middle = (one: Placement) => 2 * one[across] + SIZES[one.size][1 - side]
    const gap = (one: Placement) => (along > 0 ? one[place] - end(here) : here[place] - end(one))
    const isInRow = (one: Placement) => one.row < here.row + SIZES[here.size][1] && here.row < one.row + SIZES[one.size][1]
    const ahead = placed.filter((one) => one.id !== id && gap(one) >= 0 && (dy !== 0 || isInRow(one)))
    return ahead.sort((one, other) => gap(one) - gap(other) || Math.abs(middle(one) - middle(here)) - Math.abs(middle(other) - middle(here)))[0]?.id
  }

  /** The card at the other end of the line of `id`, where a step past the last one goes, if there is another. */
  opposite(id: string, dx: number, dy: number, placed: Placement[]): string | undefined {
    const here = placed.find((one) => one.id === id)
    if (!here) return undefined
    const [side, place, along, across] = dy ? [1, 'row', dy, 'column'] as const : [0, 'column', dx, 'row'] as const
    const line = placed.filter((one) => one[across] < here[across] + SIZES[here.size][1 - side] && here[across] < one[across] + SIZES[one.size][1 - side])
    const start = (one: Placement) => (along > 0 ? one[place] : -(one[place] + SIZES[one.size][side]))
    const far = line.sort((one, other) => start(one) - start(other) || Math.abs(one[across] - here[across]) - Math.abs(other[across] - here[across]))[0].id
    return far === id ? undefined : far
  }

  private cellOf(at: number): Cell {
    return { row: Math.floor(at / this.columns), column: at % this.columns }
  }

  private inside({ row, column }: Cell, size: Size): Cell {
    return { row: Math.max(row, 0), column: Math.min(Math.max(column, 0), this.columns - SIZES[size][0]) }
  }

  private covered({ row, column }: Cell, size: Size): string[] {
    const [columns, rows] = SIZES[size]
    return Array.from({ length: columns * rows }, (_, at) => nameOf(row + Math.floor(at / columns), column + (at % columns)))
  }

  private fits(size: Size, cell: Cell, taken: Set<string>): boolean {
    return cell.column + SIZES[size][0] <= this.columns && this.covered(cell, size).every((name) => !taken.has(name))
  }

  private free(size: Size, from: number, taken: Set<string>): Cell {
    for (let at = from; ; at++) {
      const cell = this.cellOf(at)
      if (this.fits(size, cell, taken)) return cell
    }
  }
}
