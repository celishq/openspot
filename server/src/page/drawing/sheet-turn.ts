import { Copy } from './copy.ts'
import { Glass } from './glass.ts'
import { type Box, boxOf, fade, play } from './play.ts'
import type { Runs } from './runs.ts'
import { TIMES, type Timing } from './spring.ts'

/** The bar that a sheet leaves beside the one pushed over it, how far it is from that one, and how much of its height goes at each end, in points, as in the app. */
const BAR = 8
const GAP = 8
const ENDS = 26

/** The part of its width under which a sheet that turns into a bar shows nothing of what it holds. */
const FADE_WIDTH = 0.3

/** The last part of the way, in which a sheet gives way to the bar that it became: by then it is nearly as thin. */
const HANDOVER = 0.03

/** How a person goes from one sheet to another: to a new one, back or forward to one they were on, or back with the one they leave dropped. */
export type Turn = 'push' | 'back' | 'forward' | 'pop'

/** The side of a sheet on which a bar lies: that of the sheets behind it, or of those ahead. */
type Side = 'behind' | 'ahead'

/** The bar on `side` of a sheet at `box`. */
const barAt = ({ x, y, width, height }: Box, side: Side): Box => ({ x: side === 'behind' ? x - GAP - BAR : x + width + GAP, y: y + ENDS, width: BAR, height: Math.max(height - 2 * ENDS, BAR) })

/** The bars beside the sheet of `root`. */
export const barsOf = (root: Element) => [...root.querySelectorAll<HTMLElement>('.w-edge')]

/** Makes `change`, which shows another sheet: the one before it shrinks to a bar on the side it goes to, and the new one grows out of a bar on the other. When that one is still on its way out, both go on from where they are seen. */
export function turnSheet(root: Element, runs: Runs, turn: Turn, change: () => void): void {
  const old = root.querySelector<HTMLElement>('.w-sheet')
  if (!old) {
    change()
    return
  }
  const last = runs.copyOf(old)?.sheet
  const midway = last ? { key: last.dataset.key, box: new Glass(last).box, opacity: opacityOf(last) } : undefined
  const [seen, shown] = [new Glass(old).box, opacityOf(old)]
  const edges = new Map(barsOf(root).map((edge) => [edge.dataset.key, boxOf(edge)]))
  runs.halt()
  const from = boxOf(old)
  const copy = new Copy('sheet', old.closest('.w-glass') as HTMLElement)
  change()
  const sheet = root.querySelector<HTMLElement>('.w-sheet')
  if (!sheet || sheet === old) return
  runs.halt()
  const to = boxOf(sheet)
  const [side, other]: Side[] = turn === 'push' || turn === 'forward' ? ['behind', 'ahead'] : ['ahead', 'behind']
  const time = TIMES.grow
  const gone = copy.lay({ left: `${from.x}px`, top: `${from.y}px`, width: `${from.width}px`, height: `${from.height}px` }).sheet as HTMLElement
  const bar = barAt(to, side)
  const back = midway?.key === sheet.dataset.key ? midway : undefined
  const comes = back ? between(back.opacity, 1) : turn === 'push' ? between(0, 1) : undefined
  const end = turn === 'pop' ? { ...bar, x: bar.x + BAR / 2, width: 0 } : bar
  const moved = barsOf(root).map((edge) => {
    const was = edges.get(edge.dataset.key)
    const now = boxOf(edge)
    if (edge.dataset.key === `edge:${old.dataset.key?.replace('sheet:', '')}`) {
      const rest = Number(getComputedStyle(edge).opacity)
      return fade(edge, handover(0, rest), time)
    }
    if (!was) return play(edge, [{ opacity: 0 }, { opacity: getComputedStyle(edge).opacity }], time, true)
    return play(edge, [{ transformOrigin: '0 0', transform: `translate(${was.x - now.x}px, ${was.y - now.y}px) scale(1, ${was.height / now.height})` }, { transformOrigin: '0 0', transform: 'translate(0px, 0px) scale(1, 1)' }], time, true)
  })
  runs.keep(sheet, [
    ...fitted(sheet, to, [back?.box ?? barAt(from, other), to], time, comes),
    ...fitted(gone, from, [seen, end], time, turn === 'pop' ? between(shown, 0) : handover(shown, 0)),
    ...moved,
  ], to, 'shown', copy)
}

const opacityOf = (part: Element) => Number(getComputedStyle(part).opacity)

/** An opacity that stays `from` until the handover, and is `to` after it. */
const handover = (from: number, to: number) => (progress: number) => between(from, to)(Math.max(progress - 1 + HANDOVER, 0) / HANDOVER)

/** An opacity that goes from `from` to `to`. */
const between = (from: number, to: number) => (progress: number) => from + (to - from) * Math.min(progress, 1)

/** Moves `sheet`, which lies at `own`, from one of `boxes` to the other. What it holds shrinks with its height alone, stays in its middle, and shows the less the narrower it is, as in the app. */
function fitted(sheet: HTMLElement, own: Box, boxes: [Box, Box], time: Timing, opacity?: (progress: number) => number): Animation[] {
  const shares = boxes.map(({ width }) => width / own.width)
  const shown = (progress: number) => (between(shares[0], shares[1])(progress) - FADE_WIDTH) / (1 - FADE_WIDTH)
  const inside = [...sheet.children].flatMap((child) => {
    const box = boxOf(child)
    const transformOrigin = `${own.x + own.width / 2 - box.x}px ${own.y - box.y}px`
    return [play(child, boxes.map(({ height }) => ({ transformOrigin, transform: `scale(${Math.min(height / own.height, 1)})` })), time, true), fade(child, shown, time)]
  })
  return [...new Glass(sheet).move({ boxes, own, opacity, isCentred: true }, time), ...inside]
}
