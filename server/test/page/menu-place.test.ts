import { describe, expect, it } from 'vitest'
import { menuPlace } from '../../src/page/acts/menu-place.ts'

const ROOM = { width: 1000, height: 600 }
const SIZE = { width: 214, height: 100 }
const row = (y: number, x = 100, width = 800) => ({ x, y, width, height: 40 })

describe('where a menu opens', () => {
  it('stands under its row, at its left', () => expect(menuPlace(row(100), SIZE, ROOM)).toEqual({ x: 100, top: 148, side: 'left' }))
  it('stands at the right of what lies in the right half', () => expect(menuPlace(row(100, 600, 300), SIZE, ROOM)).toEqual({ x: 686, top: 148, side: 'right' }))
  it('stands over its row when there is no room under it, and grows up from there', () => expect(menuPlace(row(500), SIZE, ROOM)).toEqual({ x: 100, bottom: 108, side: 'left' }))
  it('starts at the pointer, or ends there near the edge', () => {
    expect(menuPlace(row(100), SIZE, ROOM, { x: 300, y: 110 })).toEqual({ x: 300, top: 148, side: 'left' })
    expect(menuPlace(row(100), SIZE, ROOM, { x: 900, y: 110 })).toEqual({ x: 686, top: 148, side: 'right' })
  })
  it('stays in the window when it fits neither under nor over', () => {
    const { x, top } = menuPlace(row(100, 100, 800), { width: 214, height: 560 }, ROOM, { x: 300, y: 120 })
    expect([x, top]).toEqual([300, 32])
  })
})
