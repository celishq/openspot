import type { Copy } from './copy.ts'

/** How a part is when its motion is over: on the page, or gone from it. */
export type End = 'shown' | 'gone'

/** A part in motion: its animations, the place it goes to as the page lays it out, so a drawing that leaves that place alone lets it go on, how it ends, and the copy that goes with it. */
type Run = { all: Animation[]; laid: string; end: End; copy?: Copy }

/** The part of its way under which a motion is as good as over, so it isn't turned round. */
const REST = 0.02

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

  keep(part: Element, all: Animation[], end: End = 'shown', copy?: Copy): void {
    this.all.set(part, { all, laid: laidAt(part), end, copy })
    all[0].addEventListener('finish', () => {
      const run = this.all.get(part)
      if (run?.all !== all || run.end === 'gone') return
      this.all.delete(part)
      for (const each of all) each.cancel()
      copy?.remove()
    })
  }

  /** Turns the way between a card and its sheet, `part`, round where it is, to its other `end`; whether it was still far enough from its end. */
  turn(part: Element, end: End): boolean {
    const run = this.all.get(part)
    const progress = run?.all[0].effect?.getComputedTiming().progress
    if (run?.copy?.of !== 'card' || run.end === end || typeof progress !== 'number') return false
    if ((run.all[0].playbackRate > 0 ? 1 - progress : progress) < REST) return false
    for (const each of run.all) each.playbackRate *= -1
    run.end = end
    return true
  }

  /** Waits until the motion of `part` is over; whether the part has left, and was not brought back. */
  async left(part: Element): Promise<boolean> {
    try {
      await this.all.get(part)?.all[0].finished
    } catch {
      return false
    }
    return this.all.get(part)?.end === 'gone'
  }

  /** Waits until the motion of `part`, if it has one, is over and has let go of it. */
  async over(part: Element): Promise<void> {
    await this.all.get(part)?.all[0].finished.catch(() => undefined)
    await new Promise((resolve) => setTimeout(resolve))
  }

  /** The copy that goes with the motion of `part`. */
  copyOf(part: Element): Copy | undefined {
    return this.all.get(part)?.copy
  }

  /** Whether `part` is on its way to its place, and not out of the page. */
  comes(part: Element): boolean {
    return this.all.get(part)?.end === 'shown'
  }

  /** Stops each motion whose part has left the page or has a new place, so it can be measured where it is drawn; a sheet goes on, since what it holds stays as it is until it is there. */
  clear(): void {
    for (const [part, run] of this.all) if (!part.isConnected || (run.end === 'shown' && !part.matches('.w-sheet') && (part.matches('.w-held') || run.laid !== laidAt(part)))) this.stop(part, run)
  }

  /** Stops what `clear` stops, and a sheet that comes. */
  halt(): void {
    this.clear()
    for (const [part, run] of this.all) if (run.end === 'shown' && part.matches('.w-sheet')) this.stop(part, run)
  }

  private stop(part: Element, { all, copy }: Run): void {
    for (const each of all) each.cancel()
    copy?.remove()
    this.all.delete(part)
  }
}
