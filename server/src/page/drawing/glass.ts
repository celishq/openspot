import { type Box, boxOf, play } from './play.ts'
import type { Timing } from './spring.ts'

/** The panes around a sheet, from the outermost: which corner of the glass each one holds, 0 for the left or the top and 1 for the right or the bottom. */
const PANES = [[0, 0], [1, 0], [0, 1], [1, 1]] as const

/**
 * The glass around `sheet`. As it moves, each pane only slides, with one corner of its own on a corner of the glass, and the glass is
 * where all four lie over each other. So its corners stay round, nothing is laid out again, and the browser can move it without the page.
 * The innermost holds the light and the ring on the edge of each pane; the light is that of a card, its line and its top, each one layer, so edges that lie over each other are no brighter.
 */
export const glass = (sheet: string) =>
  `<div class="w-glass"><i class="w-cast"></i>${PANES.reduce((inside) => `<div class="w-pane">${inside}</div>`, `${sheet}${['line', 'top'].map((part) => `<div class="w-light w-${part}">${'<i></i>'.repeat(PANES.length)}</div>`).join('')}${'<i class="w-ring"></i>'.repeat(PANES.length)}`)}</div>`

const panesOf = (sheet: Element) => [...(sheet.closest('.w-glass')?.querySelectorAll<HTMLElement>('.w-pane') ?? [])]

/** Where the glass of `sheet` is seen, also as it moves. */
export function glassBox(sheet: Element): Box {
  const boxes = panesOf(sheet).map(boxOf)
  if (!boxes.length) return boxOf(sheet)
  const [x, y] = [Math.max(...boxes.map((box) => box.x)), Math.max(...boxes.map((box) => box.y))]
  return { x, y, width: Math.min(...boxes.map((box) => box.x + box.width)) - x, height: Math.min(...boxes.map((box) => box.y + box.height)) - y }
}

/** How a glass moves: where it is seen first and last, where it lies, how much of it shows on the way, and whether what it holds stays in its middle and not at its left. */
export interface Way {
  boxes: [from: Box, to: Box]
  own: Box
  opacity?: Keyframe[]
  isCentred?: boolean
}

const moved = (x: number, y: number) => `translate(${x}px, ${y}px)`

/** Moves the glass of `sheet` its `way`. The sheet keeps one size, as large as the glass ever is, and what it holds keeps its own. */
export function moveGlass(sheet: HTMLElement, { boxes, own, opacity, isCentred = false }: Way, time: Timing): Animation[] {
  const [width, height] = [Math.max(own.width, ...boxes.map((box) => box.width)), Math.max(own.height, ...boxes.map((box) => box.height))]
  const held = (part: Element, look: Keyframe) => play(part, [look, look], time, true)
  const size = { width: `${width}px`, height: `${height}px`, flexShrink: 0, flexGrow: 0 }
  const room = { marginRight: `${own.width - width}px`, marginBottom: `${own.height - height}px` }
  const children = [...sheet.children].map((child) => {
    const { offsetWidth, offsetHeight } = child as HTMLElement
    return [child, { width: `${offsetWidth}px`, height: `${offsetHeight}px`, flexShrink: 0, flexGrow: 0 }] as const
  })
  const at = PANES.map(([right, bottom]) => boxes.map((box) => ({ x: box.x - own.x + right * (box.width - width), y: box.y - own.y + bottom * (box.height - height) })))
  const inside = boxes.map((box) => ({ x: box.x - own.x + (isCentred ? (box.width - own.width) / 2 : 0), y: box.y - own.y }))
  const slides = [...at, inside].map((places, index, all) => places.map((place, step) => {
    const outer = index ? all[index - 1][step] : { x: 0, y: 0 }
    return { transform: moved(place.x - outer.x, place.y - outer.y) }
  }))
  const panes = panesOf(sheet)
  const innermost = at[PANES.length - 1]
  const wrap = sheet.closest('.w-glass')
  const cast = wrap?.querySelector('.w-cast')
  const lights = [...(wrap?.querySelectorAll('.w-light') ?? [])]
  const edges = [...lights.map((light) => [...light.children]), ringsOf(sheet)]
  return [
    play(sheet, slides[PANES.length], time, true),
    held(sheet, size),
    ...children.map(([child, look]) => held(child, look)),
    ...panes.flatMap((pane, index) => [play(pane, slides[index], time, true), held(pane, { ...size, ...(index ? {} : room), overflow: 'clip' })]),
    ...edges.flatMap((four) => four.map((edge, index) => play(edge, at[index].map((place, step) => ({ transform: moved(place.x - innermost[step].x, place.y - innermost[step].y) })), time, true))),
    ...(cast ? [play(cast, boxes.map((box) => ({ transformOrigin: '0 0', transform: `${moved(box.x - own.x, box.y - own.y)} scale(${box.width / own.width}, ${box.height / own.height})` })), time, true)] : []),
    ...(opacity ? [sheet, cast, ...lights].flatMap((part) => (part ? [play(part, dimmed(opacity, part), time, true)] : [])) : []),
  ]
}

/** The steps of `opacity` for a part that rests at an opacity of its own. */
function dimmed(opacity: Keyframe[], part: Element): Keyframe[] {
  const own = Number(getComputedStyle(part).opacity)
  return opacity.map((step) => ({ ...step, opacity: Number(step.opacity) * own }))
}

/** The ring on the edge of each pane of `sheet`, for a card that was chosen. */
export const ringsOf = (sheet: Element) => [...(sheet.parentElement?.querySelectorAll<HTMLElement>(':scope > .w-ring') ?? [])]
