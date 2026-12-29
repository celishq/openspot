import type { State } from './view.ts'

/** A line of the menu: what it says, and what choosing it does. */
export type MenuLine = { label: string; icon?: string; isBad?: boolean; run: () => void }

/** A point of the window. */
export type Point = { x: number; y: number }

/** The widest menu, in points. */
const WIDEST = 320

/** Where the menu of `lines` opens inside the window: at the point `at`, or else under the end of `from`. */
export function menuOn(from: Element, lines: MenuLine[], at?: Point): State['menu'] {
  const { right, bottom } = from.getBoundingClientRect()
  const { x, y } = at ?? { x: right, y: bottom + 4 }
  const isOnLeft = at !== undefined && x + WIDEST < innerWidth
  const side = isOnLeft ? `left:${x}px;transform-origin:top left` : `right:${innerWidth - x}px`
  return { lines, place: `${side};top:${Math.max(8, Math.min(y, innerHeight - lines.length * 32 - 20))}px` }
}
