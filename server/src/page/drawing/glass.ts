import { type Box, boxOf, fade, play } from './play.ts'
import type { Timing } from './spring.ts'

/** The panes around a sheet, from the outermost: which corner of the glass each one holds, 0 for the left or the top and 1 for the right or the bottom. */
const PANES = [[0, 0], [1, 0], [0, 1], [1, 1]] as const

/** How a glass moves: where it is seen first and last, where it lies, how round it is at each end when that differs, how much of it shows on the way, and whether what it holds stays in its middle and not at its left. */
export interface Way {
  boxes: [from: Box, to: Box]
  own: Box
  radii?: [from: string, to: string]
  opacity?: (progress: number) => number
  isCentred?: boolean
}

type Size = { width: number; height: number }
type Place = { x: number; y: number }

const slide = (x: number, y: number) => `translate(${x}px, ${y}px)`

/** How far each of `places` is from where `outer` is then, as steps of a slide. */
const from = (outer: Place[] | undefined, places: Place[]): Keyframe[] => places.map(({ x, y }, step) => ({ transform: slide(x - (outer?.[step].x ?? 0), y - (outer?.[step].y ?? 0)) }))

/** Holds a part at `size`, whatever lies around it. */
const sized = ({ width, height }: Size): Keyframe => ({ width: `${width}px`, height: `${height}px`, flexShrink: 0, flexGrow: 0 })

/**
 * The glass around `sheet`. As it moves, each pane only slides, with one corner of its own on a corner of the glass, and the glass is
 * where all four lie over each other. So its corners stay round, nothing is laid out again, and the browser can move it without the page.
 */
export class Glass {
  private readonly sheet: HTMLElement
  private readonly whole: HTMLElement
  private readonly panes: HTMLElement[]
  /** The ring on the edge of each pane, for a card that was chosen. */
  readonly rings: HTMLElement[]

  constructor(sheet: HTMLElement) {
    this.sheet = sheet
    this.whole = sheet.closest('.w-glass') as HTMLElement
    this.panes = this.all('.w-pane')
    this.rings = this.all('.w-ring')
  }

  /**
   * Its shadow is one of the size at each end, which give way to each other, so no corner is stretched; a blur of what lies behind has a layer of its own, for a browser rounds it by its own corners alone.
   * The innermost pane holds the light and the ring on the edge of each; the line and the top of the light are one layer each, so edges that lie over each other are no brighter.
   */
  static around(sheet: string): string {
    const lights = ['hair', 'crest'].map((part) => `<div class="w-light w-${part}">${'<i></i>'.repeat(PANES.length)}</div>`).join('')
    const inside = PANES.reduce((held) => `<div class="w-pane">${held}</div>`, `${sheet}${lights}${'<i class="w-ring"></i>'.repeat(PANES.length)}`)
    return `<div class="w-glass"><div class="w-cast"><i></i><i></i></div><i class="w-blur"></i>${inside}</div>`
  }

  /** Where it is seen, also as it moves. */
  get box(): Box {
    const boxes = this.panes.map(boxOf)
    const [x, y] = [Math.max(...boxes.map((box) => box.x)), Math.max(...boxes.map((box) => box.y))]
    return { x, y, width: Math.min(...boxes.map((box) => box.x + box.width)) - x, height: Math.min(...boxes.map((box) => box.y + box.height)) - y }
  }

  /** Moves it its `way`. The sheet keeps one size, as large as the glass ever is, and what it holds keeps its own. */
  move(way: Way, time: Timing): Animation[] {
    const { boxes, own, radii, opacity } = way
    const size = { width: Math.max(own.width, ...boxes.map((box) => box.width)), height: Math.max(own.height, ...boxes.map((box) => box.height)) }
    return [
      ...this.slides(way, size, time),
      ...this.sizes(own, size, time),
      ...this.shadows(way, time),
      ...this.blurs(way, time),
      ...(radii && radii[0] !== radii[1] ? this.rounds(radii, time) : []),
      ...(opacity ? this.shows(opacity, time) : []),
    ]
  }

  private all(at: string): HTMLElement[] {
    return [...this.whole.querySelectorAll<HTMLElement>(at)]
  }

  /** Slides the sheet first, whose motion stands for all, then each pane inside the last, and what is drawn on the edge of each. */
  private slides({ boxes, own, isCentred = false }: Way, { width, height }: Size, time: Timing): Animation[] {
    const corners = PANES.map(([right, bottom]) => boxes.map((box) => ({ x: box.x - own.x + right * (box.width - width), y: box.y - own.y + bottom * (box.height - height) })))
    const inside = boxes.map((box) => ({ x: box.x - own.x + (isCentred ? (box.width - own.width) / 2 : 0), y: box.y - own.y }))
    const innermost = corners[PANES.length - 1]
    const edges = [...this.all('.w-light').map((light) => [...light.children]), this.rings]
    return [
      play(this.sheet, from(innermost, inside), time, true),
      ...this.panes.map((pane, index) => play(pane, from(corners[index - 1], corners[index]), time, true)),
      ...edges.flatMap((four) => four.map((edge, index) => play(edge, from(innermost, corners[index]), time, true))),
    ]
  }

  /** Holds the sheet and its panes at `size`, and each part of the sheet at its own. */
  private sizes(own: Size, size: Size, time: Timing): Animation[] {
    const held = (part: Element, look: Keyframe) => play(part, [look, look], time, true)
    const parts = ([...this.sheet.children] as HTMLElement[]).map((part) => [part, sized({ width: part.offsetWidth, height: part.offsetHeight })] as const)
    const room = { marginRight: `${own.width - size.width}px`, marginBottom: `${own.height - size.height}px` }
    return [
      held(this.sheet, sized(size)),
      ...parts.map(([part, look]) => held(part, look)),
      ...this.panes.map((pane, index) => held(pane, { ...sized(size), ...(index ? {} : room), overflow: 'clip' })),
    ]
  }

  /** Moves the shadow that is right at each end of the way, and shows it the more the nearer that end is. */
  private shadows({ boxes, own, radii }: Way, time: Timing): Animation[] {
    return this.all('.w-cast i').flatMap((shadow, end) => {
      const [width, height] = [Math.max(boxes[end].width, 1), Math.max(boxes[end].height, 1)]
      const size = { inset: '0 auto auto 0', width: `${width}px`, height: `${height}px`, ...(radii ? { borderRadius: radii[end] } : {}) }
      return [
        play(shadow, [size, size], time, true),
        play(shadow, boxes.map((box, step) => ({ transformOrigin: '0 0', transform: `${slide(box.x - own.x, box.y - own.y)} scale(${box.width / width}, ${box.height / height})`, opacity: step === end ? 1 : 0 })), time, true),
      ]
    })
  }

  private blurs({ boxes, own }: Way, time: Timing): Animation[] {
    return this.all('.w-blur').filter(isBlurred).map((part) => play(part, boxes.map((box) => ({ inset: 'auto', left: `${box.x - own.x}px`, top: `${box.y - own.y}px`, width: `${box.width}px`, height: `${box.height}px` })), time, true))
  }

  private rounds(radii: [string, string], time: Timing): Animation[] {
    return [this.whole, ...this.panes, this.sheet].map((part) => play(part, radii.map((borderRadius) => ({ borderRadius })), time, true))
  }

  /** Shows it by `opacity`, each part from what it rests at. */
  private shows(opacity: (progress: number) => number, time: Timing): Animation[] {
    return [this.sheet, ...this.all('.w-cast, .w-light'), ...this.all('.w-blur').filter(isBlurred)].map((part) => {
      const own = Number(getComputedStyle(part).opacity)
      return fade(part, (progress) => opacity(progress) * own, time)
    })
  }
}

/** Whether `part` blurs what lies behind it, as over a wallpaper. */
function isBlurred(part: Element): boolean {
  const { backdropFilter, webkitBackdropFilter } = getComputedStyle(part) as CSSStyleDeclaration & { webkitBackdropFilter?: string }
  return (backdropFilter || webkitBackdropFilter || 'none') !== 'none'
}
