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

/** Plays `frames` on `part`, held at both ends until it is over, or until its owner stops it when `isOwned`: WebKit shows the first frame once more when the end is not held. */
export function play(part: Element, frames: Keyframe[], time: Timing, isOwned = false): Animation {
  const animation = part.animate(frames, { ...time, fill: 'both' })
  if (!isOwned) animation.addEventListener('finish', () => animation.cancel())
  return animation
}

/** Shows `part` by `opacity` of how far the motion is, until its owner stops it. The curve is in the steps and not on them: Safari leaves a fade of more than two steps on a curve to the page, which falls behind the glass. */
export function fade(part: Element, opacity: (progress: number) => number, time: Timing): Animation {
  const steps = Array.from({ length: STEPS + 1 }, (_, at) => ({ opacity: Math.min(Math.max(opacity(progressAt(time, at / STEPS)), 0), 1) }))
  return play(part, steps, { ...time, easing: 'linear' }, true)
}
