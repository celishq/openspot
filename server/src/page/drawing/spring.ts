/** A time and the curve it runs on, as an animation and a transition take them. */
export interface Timing {
  duration: number
  easing: string
}

/** How far from its end a spring counts as at rest, by its turns: a thousandth of the way is left there. */
const REST = 9.2 / (2 * Math.PI)

/** The curves of a spring with no bounce and of one with a bounce of 0.2, each within 0.025 of SwiftUI's own. Safari runs a motion apart from the page, at the full rate of the screen, only on a curve like these, not on `linear()` with points. */
const SMOOTH = 'cubic-bezier(0.277, 0.44, 0.036, 1.017)'
const BOUNCY = 'cubic-bezier(0.284, 0.48, 0.013, 1.18)'

/** The spring that SwiftUI calls `.spring(duration:bounce:)`, for `duration` milliseconds, until it rests. */
const spring = (duration: number, easing = SMOOTH): Timing => ({ duration: Math.round(duration * REST), easing })

/** The curve that CSS calls `ease-out`. */
const EASE_OUT = 'cubic-bezier(0, 0, 0.58, 1)'

/** The motions of the app, by the names and the times of its MotionTokens. */
export const TIMES = {
  grow: spring(150),
  shrink: { duration: 200, easing: 'cubic-bezier(0.2, 0.1, 0.2, 1)' },
  move: spring(250),
  press: spring(200, BOUNCY),
  'fade-in': { duration: 100, easing: EASE_OUT },
  'fade-out': { duration: 120, easing: EASE_OUT },
} satisfies Record<string, Timing>

/** How far a motion of `time`, on a curve of four numbers, is after `share` of its duration. */
export function progressAt({ easing }: Timing, share: number): number {
  const [x1, y1, x2, y2] = (easing.match(/-?[\d.]+/g) ?? []).map(Number)
  const at = (one: number, two: number, t: number) => 3 * one * t * (1 - t) ** 2 + 3 * two * t * t * (1 - t) + t ** 3
  let [low, high] = [0, 1]
  for (let step = 0; step < 24; step++) {
    const middle = (low + high) / 2
    if (at(x1, x2, middle) < share) low = middle
    else high = middle
  }
  return at(y1, y2, high)
}

/** Gives the styles of a page each time as `--w-<name>`. */
export function setTimes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, { duration, easing }] of Object.entries(TIMES)) style.setProperty(`--w-${name}`, `${duration}ms ${easing}`)
}
