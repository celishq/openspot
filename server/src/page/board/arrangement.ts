import type { Size } from '../../frame/html/card.ts'
import { isSize, type RemoteSpot } from '../remote-spot.ts'
import { type Cell, Grid, type Placement } from './grid.ts'

type Places = Record<string, Record<string, Cell>>

const isTable = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null && !Array.isArray(value)
const isCount = (value: unknown): value is number => Number.isInteger(value) && Number(value) >= 0 && Number(value) < 1000
const entries = (value: unknown) => Object.entries(isTable(value) ? value : {})

/** What a person changed of the board that the server gives: the spots they hid, the sizes they chose, and the places of the cards at each number of columns. */
export class Arrangement {
  private readonly hidden: string[]
  private readonly sizes: Record<string, Size>
  private readonly places: Places

  constructor(hidden: string[] = [], sizes: Record<string, Size> = {}, places: Places = {}) {
    this.hidden = hidden
    this.sizes = sizes
    this.places = places
  }

  /** The one that `text` holds, less each part of it that says nothing. */
  static read(text: string | null): Arrangement {
    let kept: unknown
    try {
      kept = JSON.parse(text ?? '')
    } catch {}
    if (!isTable(kept)) return new Arrangement()
    const hidden = Array.isArray(kept.hidden) ? kept.hidden.filter((id) => typeof id === 'string') : []
    const sizes = Object.fromEntries(entries(kept.sizes).filter((entry): entry is [string, Size] => isSize(entry[1])))
    const cells = (of: unknown) => entries(of).flatMap(([id, cell]) => (Array.isArray(cell) && isCount(cell[0]) && isCount(cell[1]) ? [[id, { row: cell[0], column: cell[1] }] as const] : []))
    return new Arrangement(hidden, sizes, Object.fromEntries(entries(kept.places).map(([columns, of]) => [columns, Object.fromEntries(cells(of))])))
  }

  get text(): string {
    const places = Object.entries(this.places).map(([columns, of]) => [columns, Object.fromEntries(Object.entries(of).map(([id, { row, column }]) => [id, [row, column]]))])
    return JSON.stringify({ hidden: this.hidden, sizes: this.sizes, places: Object.fromEntries(places) })
  }

  /** Whether it changes nothing. */
  get isEmpty(): boolean {
    return !this.hidden.length && !Object.keys(this.sizes).length && !Object.keys(this.places).length
  }

  hides(id: string): boolean {
    return this.hidden.includes(id)
  }

  hide(id: string): Arrangement {
    return new Arrangement([...this.hidden.filter((each) => each !== id), id], this.sizes, this.places)
  }

  show(id: string): Arrangement {
    return new Arrangement(this.hidden.filter((each) => each !== id), this.sizes, this.places)
  }

  /** The one whose card `id` has `size`, at every number of columns. */
  sized(id: string, size: Size): Arrangement {
    return new Arrangement(this.hidden, { ...this.sizes, [id]: size }, this.places)
  }

  /** The one whose cards lie as `placed` says at `columns`. */
  placed(columns: number, placed: Placement[]): Arrangement {
    const cells = Object.fromEntries(placed.map(({ id, row, column }) => [id, { row, column }]))
    return new Arrangement(this.hidden, this.sizes, { ...this.places, [columns]: { ...this.places[columns], ...cells } })
  }

  /** Where the shown ones of `spots` lie on a board of `columns`. */
  place(spots: RemoteSpot[], columns: number): Placement[] {
    const cells = this.places[columns] ?? {}
    return new Grid(columns).place(spots.filter(({ id }) => !this.hides(id)).map(({ id, sizes }) => ({ id, cell: cells[id], size: sizes.includes(this.sizes[id]) ? this.sizes[id] : sizes[0] })))
  }
}
