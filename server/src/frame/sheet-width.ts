/** How wide a frame asks its sheet to be: as a count of cells, each as wide as the smallest card, or the whole window. */
export type SheetWidth = number | 'full'

/** The fewest cells of a sheet, as on the Mac's panel, and the most. */
const LEAST = 4
const MOST = 16

/** What the `width` of a frame takes, in words. */
export const WIDTHS = `${LEAST} to ${MOST} or full`

/** The width that `text` asks for, if it's one. */
export function sheetWidthOf(text?: string): SheetWidth | undefined {
  if (text === 'full') return text
  const cells = text && /^\d+$/.test(text) ? Number(text) : 0
  return cells >= LEAST && cells <= MOST ? cells : undefined
}
