import { type Box, boxOf, faded, play } from './play.ts'
import type { Runs } from './runs.ts'
import { TIMES, type Timing } from './spring.ts'

/** The bar that a sheet leaves beside the one pushed over it, how far it is from that one, how much of its height goes at each end, and the padding of a sheet, in points, as in the app. */
const BAR = 8
const GAP = 8
const ENDS = 26
const PADDING = 13

/** The part of its width under which a sheet that turns into a bar shows nothing. */
const FADE_WIDTH = 0.3

/** How a person goes from one sheet to another: to a new one, back or forward to one they were on, or back with the one they leave dropped. */
export type Turn = 'push' | 'back' | 'forward' | 'pop'

/** The bar on the left or on the right of a sheet at `box`. */
const barAt = ({ x, y, width, height }: Box, isLeft: boolean): Box => ({ x: isLeft ? x - GAP - BAR : x + width + GAP, y: y + ENDS, width: BAR, height: Math.max(height - 2 * ENDS, BAR) })

/** The bars beside the sheet of `root`. */
export const barsOf = (root: Element) => [...root.querySelectorAll<HTMLElement>('.w-edge')]

/** Makes `change`, which shows another sheet: the one before it shrinks to a bar on the side it goes to, and the new one grows out of a bar on the other. */
export function turnPage(root: Element, runs: Runs, turn: Turn, change: () => void): void {
  const old = root.querySelector<HTMLElement>('.w-sheet')
  if (!old) {
    change()
    return
  }
  runs.halt()
  const from = boxOf(old)
  const edges = new Map(barsOf(root).map((edge) => [edge.dataset.key, boxOf(edge)]))
  const scrolls = [...old.children].map(({ scrollTop }) => scrollTop)
  const leaving = old.cloneNode(true) as HTMLElement
  change()
  const sheet = root.querySelector<HTMLElement>('.w-sheet')
  if (!sheet || sheet === old) return
  runs.halt()
  const to = boxOf(sheet)
  const isLeft = turn === 'push' || turn === 'forward'
  const time = TIMES.grow
  leaving.classList.add('w-leaving')
  leaving.removeAttribute('data-key')
  leaving.inert = true
  leaving.ariaHidden = 'true'
  Object.assign(leaving.style, { left: `${from.x}px`, top: `${from.y}px`, width: `${from.width}px`, height: `${from.height}px` })
  document.body.append(leaving)
  for (const [at, child] of [...leaving.children].entries()) child.scrollTop = scrolls[at]
  const bar = barAt(to, isLeft)
  const end = turn === 'pop' ? { ...bar, x: bar.x + BAR / 2, width: 0 } : bar
  const moved = barsOf(root).map((edge) => {
    const was = edges.get(edge.dataset.key)
    const now = boxOf(edge)
    if (edge.dataset.key === `edge:${old.dataset.key?.replace('sheet:', '')}`) return play(edge, [{ opacity: 0 }, { opacity: 0 }], time, true)
    if (!was) return play(edge, [{ opacity: 0 }, { opacity: getComputedStyle(edge).opacity }], time, true)
    return play(edge, [{ transform: `translate(${was.x - now.x}px, ${was.y - now.y}px)`, height: `${was.height}px` }, { transform: 'none', height: `${now.height}px` }], time, true)
  })
  runs.keep(sheet, [
    ...fitted(sheet, to, [barAt(from, !isLeft), to], time),
    ...fitted(leaving, from, [from, end], time),
    ...(turn === 'push' ? [play(sheet, [{ opacity: 0 }, { opacity: 1 }], time, true)] : []),
    ...(turn === 'pop' ? [play(leaving, [{ opacity: 1 }, { opacity: 0 }], time, true)] : []),
    ...moved,
  ], to, false, leaving)
}

/** Moves `sheet`, which lies at `own`, from one of `boxes` to the other. What it holds shrinks with its height, stays in its middle, and shows only where there is room for it. */
function fitted(sheet: HTMLElement, own: Box, boxes: [Box, Box], time: Timing): Animation[] {
  const paddings = boxes.map(({ width, height }) => ({ x: Math.min(PADDING, width / 2), y: Math.min(PADDING, height / 2) }))
  const frames = boxes.map((box, at) => ({ transform: `translate(${box.x - own.x}px, ${box.y - own.y}px)`, width: `${box.width}px`, height: `${box.height}px`, padding: `${paddings[at].y}px ${paddings[at].x}px`, marginRight: `${own.width - box.width}px` }))
  const shares = boxes.map(({ width }) => width / own.width)
  const shown = faded((progress) => Math.min(Math.max((shares[0] + (shares[1] - shares[0]) * progress - FADE_WIDTH) / (1 - FADE_WIDTH), 0), 1))
  const inside = [...sheet.children].flatMap((child) => {
    const { offsetWidth, offsetHeight } = child as HTMLElement
    const box = boxOf(child)
    const [left, top] = [box.x - own.x, box.y - own.y]
    const steps = boxes.map(({ width, height }, at) => {
      const scale = Math.min(height / own.height, 1)
      const [x, y] = [scale * (left - own.width / 2) + width / 2 - (left - PADDING + paddings[at].x), scale * top - (top - PADDING + paddings[at].y)]
      return { transformOrigin: '0 0', transform: `translate(${x}px, ${y}px) scale(${scale})`, width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }
    })
    return [play(child, steps, time, true), play(child, shown, time, true)]
  })
  return [play(sheet, frames, time, true), ...inside]
}
