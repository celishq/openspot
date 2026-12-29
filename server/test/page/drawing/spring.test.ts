import { describe, expect, it } from 'vitest'
import { TIMES } from '../../../src/page/drawing/spring.ts'

/** Where a spring of SwiftUI is after `angle` of its turn, from 0 to 1, with `bounce` from 0 for none. */
function springAt(angle: number, bounce: number): number {
  const damping = 1 - bounce
  if (damping >= 1) return 1 - (1 + angle) * Math.exp(-angle)
  const swing = Math.sqrt(1 - damping * damping)
  return 1 - Math.exp(-damping * angle) * (Math.cos(swing * angle) + (damping / swing) * Math.sin(swing * angle))
}

/** Where the curve `easing` is at `time`, both from 0 to 1. */
function curveAt(easing: string, time: number): number {
  const [x1, y1, x2, y2] = [...easing.matchAll(/[\d.]+/g)].map(Number)
  const on = (one: number, two: number, at: number) => 3 * at * (1 - at) ** 2 * one + 3 * at * at * (1 - at) * two + at ** 3
  let [low, high] = [0, 1]
  for (let step = 0; step < 30; step++) {
    const middle = (low + high) / 2
    if (on(x1, x2, middle) < time) low = middle
    else high = middle
  }
  return on(y1, y2, low)
}

describe('the springs of the page', () => {
  it.each([['grow', 0], ['move', 0], ['press', 0.2]] as const)('has %s follow the spring of the app', (name, bounce) => {
    const times = Array.from({ length: 101 }, (_, at) => at / 100)
    for (const time of times) expect(Math.abs(curveAt(TIMES[name].easing, time) - springAt(time * 9.2, bounce))).toBeLessThan(0.025)
    expect(Math.max(...times.map((time) => curveAt(TIMES[name].easing, time))) > 1.001).toBe(bounce > 0)
  })

  it('take the times of the app until they rest', () => {
    expect([TIMES.grow, TIMES.move, TIMES.press].map(({ duration }) => duration)).toEqual([150, 250, 200].map((time) => Math.round((time * 9.2) / (2 * Math.PI))))
  })
})
