import { glassBox, moveGlass } from './glass.ts'
import { type Box, boxOf, faded, play } from './play.ts'
import type { Runs } from './runs.ts'
import { TIMES, type Timing } from './spring.ts'

/** The bar that a sheet leaves beside the one pushed over it, how far it is from that one, and how much of its height goes at each end, in points, as in the app. */
const BAR = 8
const GAP = 8
const ENDS = 26

/** The part of its width under which a sheet that turns into a bar shows nothing of what it holds, and from which it shows all. */
const FADE_WIDTH = 0.15
const CLEAR_WIDTH = 0.8

/** The last part of the way, in which a sheet gives way to the bar that it became, and the first, in which a new one comes. */
const HANDOVER = 0.3

/** How a person goes from one sheet to another: to a new one, back or forward to one they were on, or back with the one they leave dropped. */
export type Turn = 'push' | 'back' | 'forward' | 'pop'

/** The bar on the left or on the right of a sheet at `box`. */
const barAt = ({ x, y, width, height }: Box, isLeft: boolean): Box => ({ x: isLeft ? x - GAP - BAR : x + width + GAP, y: y + ENDS, width: BAR, height: Math.max(height - 2 * ENDS, BAR) })

/** The bars beside the sheet of `root`. */
export const barsOf = (root: Element) => [...root.querySelectorAll<HTMLElement>('.w-edge')]

/** Makes `change`, which shows another sheet: the one before it shrinks to a bar on the side it goes to, and the new one grows out of a bar on the other. When that one is still on its way out, both go on from where they are seen. */
export function turnPage(root: Element, runs: Runs, turn: Turn, change: () => void): void {
  const old = root.querySelector<HTMLElement>('.w-sheet')
  if (!old) {
    change()
    return
  }
  const last = runs.ghostOf(old)?.querySelector('.w-sheet')
  const midway = last ? { key: (last as HTMLElement).dataset.was, box: glassBox(last), opacity: opacityOf(last) } : undefined
  const [seen, shown] = [glassBox(old), opacityOf(old)]
  const edges = new Map(barsOf(root).map((edge) => [edge.dataset.key, boxOf(edge)]))
  runs.halt()
  const from = boxOf(old)
  const scrolls = [...old.children].map(({ scrollTop }) => scrollTop)
  const leaving = old.closest('.w-glass')?.cloneNode(true) as HTMLElement
  const gone = leaving.querySelector('.w-sheet') as HTMLElement
  change()
  const sheet = root.querySelector<HTMLElement>('.w-sheet')
  if (!sheet || sheet === old) return
  runs.halt()
  const to = boxOf(sheet)
  const isLeft = turn === 'push' || turn === 'forward'
  const time = TIMES.grow
  leaving.classList.add('w-leaving')
  gone.dataset.was = old.dataset.key
  gone.removeAttribute('data-key')
  leaving.inert = true
  leaving.ariaHidden = 'true'
  Object.assign(leaving.style, { left: `${from.x}px`, top: `${from.y}px`, width: `${from.width}px`, height: `${from.height}px` })
  document.body.append(leaving)
  for (const [at, child] of [...gone.children].entries()) child.scrollTop = scrolls[at]
  const bar = barAt(to, isLeft)
  const back = midway?.key === sheet.dataset.key ? midway : undefined
  const comes = back ? [{ opacity: back.opacity }, { opacity: 1 }] : turn === 'push' ? faded((progress) => Math.min(progress / HANDOVER, 1)) : undefined
  const end = turn === 'pop' ? { ...bar, x: bar.x + BAR / 2, width: 0 } : bar
  const moved = barsOf(root).map((edge) => {
    const was = edges.get(edge.dataset.key)
    const now = boxOf(edge)
    if (edge.dataset.key === `edge:${old.dataset.key?.replace('sheet:', '')}`) {
      const rest = Number(getComputedStyle(edge).opacity)
      return play(edge, handover((share) => share * rest), time, true)
    }
    if (!was) return play(edge, [{ opacity: 0 }, { opacity: getComputedStyle(edge).opacity }], time, true)
    return play(edge, [{ transformOrigin: '0 0', transform: `translate(${was.x - now.x}px, ${was.y - now.y}px) scale(1, ${was.height / now.height})` }, { transformOrigin: '0 0', transform: 'translate(0px, 0px) scale(1, 1)' }], time, true)
  })
  runs.keep(sheet, [
    ...fitted(sheet, to, [back?.box ?? barAt(from, !isLeft), to], time, comes),
    ...fitted(gone, from, [seen, end], time, handover((share) => shown * (1 - share))),
    ...moved,
  ], to, false, leaving)
}

const opacityOf = (part: Element) => Number(getComputedStyle(part).opacity)

/** The steps of an opacity that `of` gives for how far the handover is. */
const handover = (of: (share: number) => number) => faded((progress) => of(Math.max((progress - 1 + HANDOVER) / HANDOVER, 0)))

/** Moves `sheet`, which lies at `own`, from one of `boxes` to the other. What it holds shrinks with it as a whole, so no word is cut, stays in its middle, and shows only where there is room for it. */
function fitted(sheet: HTMLElement, own: Box, boxes: [Box, Box], time: Timing, opacity?: Keyframe[]): Animation[] {
  const shares = boxes.map(({ width }) => width / own.width)
  const shown = faded((progress) => Math.min(Math.max((shares[0] + (shares[1] - shares[0]) * progress - FADE_WIDTH) / (CLEAR_WIDTH - FADE_WIDTH), 0), 1))
  const inside = [...sheet.children].flatMap((child) => {
    const box = boxOf(child)
    const transformOrigin = `${own.x + own.width / 2 - box.x}px ${own.y - box.y}px`
    return [play(child, boxes.map(({ width, height }) => ({ transformOrigin, transform: `scale(${Math.min(width / own.width, height / own.height, 1)})` })), time, true), play(child, shown, time, true)]
  })
  return [...moveGlass(sheet, { boxes, own, opacity, isCentred: true }, time), ...inside]
}
