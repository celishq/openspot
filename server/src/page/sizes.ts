import { widthOf } from './board/grid.ts'

/** The widest window that is a phone's, in points. */
export const PHONE = 700

/** The widths of an open sheet, of one whose list has columns, and of the list that edits the board, as columns of cards, and the room that the list takes from the board, in points. */
export const SHEET = widthOf(6)
const WIDE_SHEET = widthOf(12)
const PANEL = widthOf(4)
export const EDIT = PANEL + 24

/** The room at each side of an open sheet, in points. */
const SIDE = 16

/** How wide a sheet with a table is in a window `room` wide. */
export const tableWidth = (room: number) => Math.min(WIDE_SHEET, room - 2 * SIDE)

/** How wide a sheet may get for a table that needs more, in a window `room` wide. */
export const roomFor = (room: number) => room - 2 * SIDE

/** Gives the styles of a page each width that the code knows too. */
export function setSizes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, width] of Object.entries({ sheet: SHEET, 'wide-sheet': WIDE_SHEET, panel: PANEL, 'edit-room': EDIT })) style.setProperty(`--w-${name}`, `${width}px`)
}
