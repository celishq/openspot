import { type Box, boxOf, play } from './play.ts'
import type { Timing } from './spring.ts'

/** The panes around a sheet, from the outermost: which corner of the glass each one holds, 0 for the left or the top and 1 for the right or the bottom. */
const PANES = [[0, 0], [1, 0], [0, 1], [1, 1]] as const

/**
 * The glass around `sheet`. As it moves, each pane only slides, with one corner of its own on a corner of the glass, and the glass is
 * where all four lie over each other. So its corners stay round, nothing is laid out again, and the browser can move it without the page.
 * Its shadow is one of the size at each end, which give way to each other, so no corner is stretched; a blur of what lies behind has a layer of its own, for a browser rounds it by its own corners alone.
 * The innermost pane holds the light and the ring on the edge of each; the line and the top of the light are one layer each, so edges that lie over each other are no brighter.
 */
export const glass = (sheet: string) =>
  `<div class="w-glass"><div class="w-cast"><i></i><i></i></div><i class="w-blur"></i>${PANES.reduce((inside) => `<div class="w-pane">${inside}</div>`, `${sheet}${['hair', 'crest'].map((part) => `<div class="w-light w-${part}">${'<i></i>'.repeat(PANES.length)}</div>`).join('')}${'<i class="w-ring"></i>'.repeat(PANES.length)}`)}</div>`

const panesOf = (sheet: Element) => [...(sheet.closest('.w-glass')?.querySelectorAll<HTMLElement>('.w-pane') ?? [])]

/** Where the glass of `sheet` is seen, also as it moves. */
export function glassBox(sheet: Element): Box {
  const boxes = panesOf(sheet).map(boxOf)
  if (!boxes.length) return boxOf(sheet)
  const [x, y] = [Math.max(...boxes.map((box) => box.x)), Math.max(...boxes.map((box) => box.y))]
  return { x, y, width: Math.min(...boxes.map((box) => box.x + box.width)) - x, height: Math.min(...boxes.map((box) => box.y + box.height)) - y }
}

/** How a glass moves: where it is seen first and last, where it lies, how round it is at each end when that differs, how much of it shows on the way, and whether what it holds stays in its middle and not at its left. */
export interface Way {
  boxes: [from: Box, to: Box]
  own: Box
  radii?: [from: string, to: string]
  opacity?: Keyframe[]
  isCentred?: boolean
}

const moved = (x: number, y: number) => `translate(${x}px, ${y}px)`

/** Moves the glass of `sheet` its `way`. The sheet keeps one size, as large as the glass ever is, and what it holds keeps its own. */
export function moveGlass(sheet: HTMLElement, { boxes, own, radii, opacity, isCentred = false }: Way, time: Timing): Animation[] {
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
  const blur = [...(wrap?.querySelectorAll('.w-blur') ?? [])].filter(isBlurred)
  const lights = [...(wrap?.querySelectorAll('.w-light') ?? [])]
  const edges = [...lights.map((light) => [...light.children]), ringsOf(sheet)]
  const isRounded = radii && radii[0] !== radii[1]
  return [
    play(sheet, slides[PANES.length], time, true),
    held(sheet, size),
    ...children.map(([child, look]) => held(child, look)),
    ...panes.flatMap((pane, index) => [play(pane, slides[index], time, true), held(pane, { ...size, ...(index ? {} : room), overflow: 'clip' })]),
    ...edges.flatMap((four) => four.map((edge, index) => play(edge, at[index].map((place, step) => ({ transform: moved(place.x - innermost[step].x, place.y - innermost[step].y) })), time, true))),
    ...[...(cast?.children ?? [])].flatMap((shadow, end) => shadowed(shadow, boxes, own, end, radii?.[end], time)),
    ...(isRounded ? [wrap, ...panes, sheet].flatMap((part) => (part ? [play(part, radii.map((borderRadius) => ({ borderRadius })), time, true)] : [])) : []),
    ...blur.map((part) => play(part, boxes.map((box) => ({ inset: 'auto', left: `${box.x - own.x}px`, top: `${box.y - own.y}px`, width: `${box.width}px`, height: `${box.height}px` })), time, true)),
    ...(opacity ? [sheet, cast, ...blur, ...lights].flatMap((part) => (part ? [play(part, dimmed(opacity, part), time, true)] : [])) : []),
  ]
}

/** Moves the shadow that is right at one `end` of the way with the glass, and shows it the more the nearer that end is. */
function shadowed(shadow: Element, boxes: [Box, Box], own: Box, end: number, borderRadius: string | undefined, time: Timing): Animation[] {
  const [width, height] = [Math.max(boxes[end].width, 1), Math.max(boxes[end].height, 1)]
  const size = { inset: '0 auto auto 0', width: `${width}px`, height: `${height}px`, ...(borderRadius ? { borderRadius } : {}) }
  return [
    play(shadow, [size, size], time, true),
    play(shadow, boxes.map((box, step) => ({ transformOrigin: '0 0', transform: `${moved(box.x - own.x, box.y - own.y)} scale(${box.width / width}, ${box.height / height})`, opacity: step === end ? 1 : 0 })), time, true),
  ]
}

/** Whether `part` blurs what lies behind it, as over a wallpaper. */
function isBlurred(part: Element): boolean {
  const { backdropFilter, webkitBackdropFilter } = getComputedStyle(part) as CSSStyleDeclaration & { webkitBackdropFilter?: string }
  return (backdropFilter || webkitBackdropFilter || 'none') !== 'none'
}

/** The steps of `opacity` for a part that rests at an opacity of its own. */
function dimmed(opacity: Keyframe[], part: Element): Keyframe[] {
  const own = Number(getComputedStyle(part).opacity)
  return opacity.map((step) => ({ ...step, opacity: Number(step.opacity) * own }))
}

/** The ring on the edge of each pane of `sheet`, for a card that was chosen. */
export const ringsOf = (sheet: Element) => [...(sheet.parentElement?.querySelectorAll<HTMLElement>(':scope > .w-ring') ?? [])]
