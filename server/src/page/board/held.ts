import { cardSize } from '../../frame/html/card.ts'
import { px } from '../../frame/html/css.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import { type Grid, type Placement, STEP } from './grid.ts'

/** The card of a `spot` that a person holds: where it lay when they took it, how far they moved it, and whether they have it by its corner. */
export type Held = { id: string; spot: RemoteSpot; from: Placement; by: { x: number; y: number }; isResize: boolean }

/** How a held card looks between two places: moved by the pointer, or stretched to it, from the smallest to the largest of its sizes. */
export function pulled({ from, by, spot, isResize }: Held): Record<string, string> {
  if (!isResize) return { transform: `translate(${px(by.x)},${px(by.y)})` }
  const choices = spot.sizes.map(cardSize)
  const own = cardSize(from.size)
  const side = (name: 'width' | 'height', far: number) => {
    const all = choices.map((each) => each[name])
    return px(Math.min(Math.max(own[name] + far, Math.min(...all)), Math.max(...all)))
  }
  return { width: side('width', by.x), height: side('height', by.y) }
}

/** The places while a held card is moved over `base`. */
function moved({ id, from, by, spot }: Held, grid: Grid, base: Placement[]): Placement[] {
  const cell = { row: Math.max(Math.round(from.row + by.y / STEP.y), 0), column: Math.min(Math.max(Math.round(from.column + by.x / STEP.x), 0), grid.columns - 1) }
  if (cell.row === from.row && cell.column === from.column) return base
  return grid.moved(id, cell, grid.fitting(from.size, cell, base.filter((one) => one.id !== id), spot.sizes), base)
}

/** The places in the size whose corner is nearest to the one the person holds. */
function resized({ id, from, by, spot }: Held, grid: Grid, base: Placement[]): Placement[] {
  const corner = ({ row, column, size }: Placement) => ({ x: column * STEP.x + cardSize(size).width, y: row * STEP.y + cardSize(size).height })
  const start = corner(from)
  const choices = spot.sizes.map((size) => (size === from.size ? base : grid.moved(id, from, size, base))).map((laid) => {
    const at = corner(laid.find((one) => one.id === id) ?? from)
    return { laid, far: Math.hypot(at.x - start.x - by.x, at.y - start.y - by.y) }
  })
  return choices.sort((one, other) => one.far - other.far)[0]?.laid ?? base
}

/** The places on `grid` while a card is held over `base`. */
export const laidBy = (held: Held, grid: Grid, base: Placement[]) => (held.isResize ? resized : moved)(held, grid, base)
