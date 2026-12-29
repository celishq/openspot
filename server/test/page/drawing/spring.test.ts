import { describe, expect, it } from 'vitest'
import { spring, springAt, TIMES } from '../../../src/page/drawing/spring.ts'

describe('the springs of the page', () => {
  it('start at rest, end there, and pass the end only when they bounce', () => {
    const way = (bounce: number) => Array.from({ length: 60 }, (_, at) => springAt(at / 40, bounce))
    expect([springAt(0, 0), springAt(0, 0.2)]).toEqual([0, 0])
    expect(Math.max(...way(0))).toBeLessThan(1)
    expect(Math.max(...way(0.2))).toBeGreaterThan(1)
    for (const bounce of [0, 0.2]) expect(Math.abs(1 - springAt(9.2 / (2 * Math.PI), bounce))).toBeLessThan(0.002)
  })

  it('take the times of the app', () => {
    expect([TIMES.grow, TIMES.move]).toEqual([spring(150), spring(250)])
    expect(TIMES.move.easing).toMatch(/^linear\(0, .*, 1\)$/)
  })
})
