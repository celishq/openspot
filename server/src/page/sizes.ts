import { widthOf } from './board/grid.ts'

/** The widest window that is a phone's, in points. */
export const PHONE = 700

/** The widths of an open sheet and of the list that edits the board, as columns of cards, and the room that the list takes from the board, in points. */
export const SHEET = widthOf(6)
const PANEL = widthOf(4)
export const EDIT = PANEL + 24

/** Gives the styles of a page each width that the code knows too. */
export function setSizes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, width] of Object.entries({ sheet: SHEET, panel: PANEL, 'edit-room': EDIT })) style.setProperty(`--w-${name}`, `${width}px`)
}
