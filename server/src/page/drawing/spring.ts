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

/** The motions of the app, by the names and the times of its MotionTokens. */
export const TIMES = {
  grow: spring(150),
  shrink: { duration: 200, easing: 'cubic-bezier(0.2, 0.1, 0.2, 1)' },
  move: spring(250),
  press: spring(200, BOUNCY),
  'fade-in': { duration: 100, easing: 'ease-out' },
  'fade-out': { duration: 120, easing: 'ease-out' },
} satisfies Record<string, Timing>

/** Gives the styles of a page each time as `--w-<name>`. */
export function setTimes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, { duration, easing }] of Object.entries(TIMES)) style.setProperty(`--w-${name}`, `${duration}ms ${easing}`)
}
