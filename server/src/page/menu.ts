import type { State } from './view.ts'

/** A line of the menu: what it says, and what choosing it does. */
export type MenuLine = { label: string; icon?: string; isBad?: boolean; run: () => void }

/** Where the menu of `lines` under `from` opens, inside the window. */
export function menuUnder(from: HTMLElement, lines: MenuLine[]): State['menu'] {
  const { right, bottom } = from.getBoundingClientRect()
  return { lines, right: innerWidth - right, top: Math.max(8, Math.min(bottom + 4, innerHeight - lines.length * 32 - 20)) }
}
