import type { SheetWidth } from '../frame/sheet-width.ts'
import { widthOf } from './board/grid.ts'

/** The widest window that is a phone's, in points. */
export const PHONE = 700

/** The widths of an open sheet that asks for none, of the panel on a Mac, and of a list beside the board with the room that it takes from it, in points. */
export const SHEET = widthOf(6)
const PANEL = widthOf(4)
export const SIDE_LIST = PANEL + 24

/** The cells of a sheet whose list has columns, when it asks for no width: the first that they fit in, or else the whole window. */
const TABLES = [12, 16]

/** The room at each side of an open sheet, in points. */
const SIDE = 16

/** The widths that a sheet with a table may take in a window `room` wide, the least first: only the one that it `asks` for, when it does. */
export function tableWidths(room: number, asks?: SheetWidth): number[] {
  const most = room - 2 * SIDE
  const cells = asks === undefined ? TABLES : asks === 'full' ? [] : [asks]
  const widths = cells.map((count) => widthOf(count)).filter((width) => width < most)
  return asks === undefined || !widths.length ? [...widths, most] : widths
}

/** Gives the styles of a page each width that the code knows too. */
export function setSizes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, width] of Object.entries({ sheet: SHEET, panel: PANEL, 'side-room': SIDE_LIST })) style.setProperty(`--w-${name}`, `${width}px`)
}
