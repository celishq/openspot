import { type Arrow, lineAfter } from '../acts/arrow.ts'
import { USABLE } from './fields.ts'

const STOPS = '.w-search, :is(.w-press, .w-button, .w-line, .w-round, .f-chip-button, .f-part)[data-press], .w-form .w-button, [data-field]'

const isText = (part: Element) => part.matches('textarea, input:not([type=checkbox], [type=radio], [type=range])')

/** What the arrows stop at on the shown sheet, by the lines it lies in: its search, its rows, its buttons and the fields that a person can edit. */
export class Stops {
  private readonly root: HTMLElement

  constructor(root: HTMLElement) {
    this.root = root
  }

  /** Goes along a line, or from one line to another, and past the last to the first under the search; whether it took the arrow, which a field that needs it keeps. */
  step(arrow: Arrow): boolean {
    const { dx, dy } = arrow
    const { lines } = this
    const active = document.activeElement
    const line = lines.find((each) => each.some((stop) => stop === active))
    if (!line || !active) return this.rest() || this.select(1)
    if (active.matches('textarea, [type=radio]') || (dx && (isText(active) || active.matches('[type=range]')))) return false
    const at = line.indexOf(active as HTMLElement)
    const next = lineAfter(lines.indexOf(line), arrow, lines.length)
    const isRound = dy > 0 && next === 0 && lines.length > 1 && lines[0][0].matches('.w-search')
    const to = dy ? lines[isRound ? 1 : next] : line
    to[Math.min(Math.max(at + dx, 0), to.length - 1)]?.focus()
    return true
  }

  /** Selects the `at`th button; whether there is one. */
  select(at: number): boolean {
    const button = this.all.filter((stop) => stop.matches('.w-button'))[at - 1]
    button?.focus()
    return button !== undefined
  }

  /** Selects the stop called `name`, or else its first row, which a menu over a list leaves it to, or a field when the sheet has no rows, as in the app. A button at the foot, whose act may destroy something, and a heading, which leads away, are only ever selected by the person. */
  rest(name?: string): boolean {
    const all = this.all.filter((stop) => !stop.matches('.w-search') && (!stop.closest('.w-foot-buttons, .f-heading') || nameOf(stop) === name))
    const hasRows = all.some((stop) => stop.matches('.w-press'))
    const first = all.find((stop) => (hasRows ? !stop.matches('[data-field]') : isText(stop)))
    const to = all.find((stop) => name !== undefined && nameOf(stop) === name) ?? first ?? all[0]
    to?.focus({ preventScroll: name === undefined })
    return to !== undefined
  }

  private get all(): HTMLElement[] {
    const all = [...this.root.querySelectorAll<HTMLElement>('.w-sheet')].flatMap((sheet) => [...sheet.querySelectorAll<HTMLElement>(STOPS)])
    return all.filter((stop) => stop.matches(`${USABLE}:not([type=radio]:not(:checked))`) && stop.getClientRects().length > 0)
  }

  private get lines(): HTMLElement[][] {
    const lines: { bottom: number; stops: HTMLElement[] }[] = []
    for (const stop of this.all) {
      const { top, bottom } = stop.getBoundingClientRect()
      const last = lines.at(-1)
      if (last && top < last.bottom && bottom > (last.stops[0].getBoundingClientRect().top)) last.stops.push(stop)
      else lines.push({ bottom, stops: [stop] })
    }
    return lines.map(({ stops }) => stops)
  }
}

/** The name of the block that `stop` presses or fills in. */
export const nameOf = (stop: HTMLElement): string | undefined => stop.dataset.press ?? stop.dataset.field
