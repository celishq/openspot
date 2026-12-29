/** A time and the curve it runs on, as an animation and a transition take them. */
export interface Timing {
  duration: number
  easing: string
}

/** How far from its end a spring counts as at rest, by its turns: a thousandth of the way is left there. */
const REST = 9.2 / (2 * Math.PI)
const POINTS = 32

/** Where a spring of SwiftUI is `turns` of its `duration` after it starts, from 0 to 1, with `bounce` from 0 for none. */
export function springAt(turns: number, bounce: number): number {
  const [angle, damping] = [2 * Math.PI * turns, 1 - bounce]
  if (damping >= 1) return 1 - (1 + angle) * Math.exp(-angle)
  const swing = Math.sqrt(1 - damping * damping)
  return 1 - Math.exp(-damping * angle) * (Math.cos(swing * angle) + (damping / swing) * Math.sin(swing * angle))
}

/** The spring that SwiftUI calls `.spring(duration:bounce:)`, for `duration` milliseconds, until it rests. */
export function spring(duration: number, bounce = 0): Timing {
  const points = Array.from({ length: POINTS + 1 }, (_, at) => (at === POINTS ? 1 : Math.round(springAt((at / POINTS) * REST, bounce) * 1e4) / 1e4))
  return { duration: Math.round(duration * REST), easing: `linear(${points.join(', ')})` }
}

/** The motions of the app, by the names and the times of its MotionTokens. */
export const TIMES = {
  grow: spring(150),
  shrink: { duration: 200, easing: 'cubic-bezier(0.2, 0.1, 0.2, 1)' },
  move: spring(250),
  press: spring(200, 0.2),
  'fade-in': { duration: 100, easing: 'ease-out' },
  'fade-out': { duration: 120, easing: 'ease-out' },
} satisfies Record<string, Timing>

/** Gives the styles of a page each time as `--w-<name>`. */
export function setTimes(style: { setProperty: (name: string, value: string) => void }): void {
  for (const [name, { duration, easing }] of Object.entries(TIMES)) style.setProperty(`--w-${name}`, `${duration}ms ${easing}`)
}
