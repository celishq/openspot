import { progressAt, type Timing } from './spring.ts'

export type Box = { x: number; y: number; width: number; height: number }

/** Whether the person asked for no motion. */
export const isStill = () => matchMedia('(prefers-reduced-motion: reduce)').matches

export const boxOf = (part: Element): Box => {
  const { left, top, width, height } = part.getBoundingClientRect()
  return { x: left, y: top, width, height }
}

/** The size that the page lays `part` out at, not rounded, before what scales it. */
export function laidSize(part: HTMLElement): { width: number; height: number } {
  const { width, height } = getComputedStyle(part)
  return { width: Number.parseFloat(width) || part.offsetWidth, height: Number.parseFloat(height) || part.offsetHeight }
}

export const isSame = (one: Box, other: Box) => (['x', 'y', 'width', 'height'] as const).every((side) => Math.abs(one[side] - other[side]) < 0.5)

const STEPS = 24

/** Plays `frames` on `part`, held at both ends until its owner stops it: WebKit shows the first frame once more when the end is not held. */
export const play = (part: Element, frames: Keyframe[], time: Timing): Animation => part.animate(frames, { ...time, fill: 'both' })

/** Lets `animation` go when it is over, since it has no owner. */
export function once(animation: Animation): Animation {
  animation.addEventListener('finish', () => animation.cancel())
  return animation
}

/** An opacity that goes from `from` to `to`. */
export const between = (from: number, to: number) => (progress: number) => from + (to - from) * Math.min(progress, 1)

/** Shows `part` by `opacity` of how far the motion is. The curve is in the steps and not on them: Safari leaves a fade of more than two steps on a curve to the page, which falls behind the glass. */
export function fade(part: Element, opacity: (progress: number) => number, time: Timing): Animation {
  const steps = Array.from({ length: STEPS + 1 }, (_, at) => ({ opacity: Math.min(Math.max(opacity(progressAt(time, at / STEPS)), 0), 1) }))
  return play(part, steps, { ...time, easing: 'linear' })
}
