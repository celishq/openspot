import type { Box } from './play.ts'

/** A part in motion: its animations, the place it goes to, as a box and as the page lays it out, so a drawing that leaves that place alone lets it go on, and the face of a card that goes with it. */
type Run = { all: Animation[]; to: Box; laid: string; isLeaving: boolean; ghost?: HTMLElement }

/** A run that was stopped, and when each of its animations began. */
type Resting = Run & { began: { start: Animation['startTime']; time: Animation['currentTime'] }[] }

/** Where the page lays a part out, which a slide of it does not change. */
const laidAt = (part: Element) => {
  const { offsetLeft, offsetTop, offsetWidth, offsetHeight } = part as HTMLElement
  return [offsetLeft, offsetTop, offsetWidth, offsetHeight].join(' ')
}

/** The motions that go on, by the part that each moves. */
export class Runs {
  private readonly all = new Map<Element, Run>()

  has(part: Element): boolean {
    return this.all.has(part)
  }

  keep(part: Element, all: Animation[], to: Box, isLeaving = false, ghost?: HTMLElement): void {
    this.all.set(part, { all, to, laid: laidAt(part), isLeaving, ghost })
    all[0].addEventListener('finish', () => {
      if (isLeaving || this.all.get(part)?.all !== all) return
      this.all.delete(part)
      for (const each of all) each.cancel()
      ghost?.remove()
    })
  }

  /** Stops each motion whose place is new, and that of a sheet, whose size it changes, so they can be measured where they are drawn; gives those of the sheet that may go on. */
  rest(): Map<Element, Resting> {
    const resting = new Map<Element, Resting>()
    for (const [part, run] of this.all) {
      if (part.isConnected && (run.isLeaving || (!part.matches('.w-sheet') && !part.matches('.w-held') && run.laid === laidAt(part)))) continue
      if (part.isConnected && part.matches('.w-sheet')) resting.set(part, { ...run, began: run.all.map(({ startTime, currentTime }) => ({ start: startTime, time: currentTime })) })
      for (const each of run.all) each.cancel()
      if (!resting.has(part)) run.ghost?.remove()
      this.all.delete(part)
    }
    return resting
  }

  /** Stops what `rest` stops, for good. */
  halt(): void {
    for (const { ghost } of this.rest().values()) ghost?.remove()
  }

  resume(part: Element, { began, ...run }: Resting): void {
    for (const [at, each] of run.all.entries()) {
      const { start, time } = began[at]
      each.play()
      if (start === null) each.currentTime = time
      else each.startTime = start
    }
    this.all.set(part, run)
  }
}
