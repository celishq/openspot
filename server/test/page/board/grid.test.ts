import { describe, expect, it } from 'vitest'
import { type Card, columnsFor, Grid } from '../../../src/page/board/grid.ts'

const card = (id: string, size: Card['size'], row?: number, column = 0): Card => ({ id, size, cell: row === undefined ? undefined : { row, column } })
const at = (placed: { id: string; row: number; column: number }[]) => placed.map(({ id, row, column }) => `${id} ${row} ${column}`)

/** The cases of the app's own PanelLayoutTests, so a card lands on the page where it lands in the app. */
describe('a grid', () => {
  const grid = new Grid(4)

  it('gives a card with no cell the first free one that fits, and keeps a held cell with the room before it empty', () => {
    expect(at(grid.place([card('a', 'small', 0, 1), card('b', 'wide')]))).toEqual(['a 0 1', 'b 0 2'])
    expect(at(grid.place([card('a', 'small', 2, 3)]))).toEqual(['a 2 3'])
  })

  it('has free cells where no card lies', () => {
    expect(grid.freeCells(2, grid.place([card('a', 'strip', 0), card('b', 'wide', 1, 1)]))).toEqual([{ row: 1, column: 0 }, { row: 1, column: 3 }])
  })

  it('moves a card whose cell is taken, or that would hang over the edge, to the next free cell', () => {
    expect(at(grid.place([card('a', 'square', 0), card('b', 'small', 1, 1)]))).toEqual(['a 0 0', 'b 1 2'])
    expect(at(grid.place([card('a', 'wide', 0, 3)]))).toEqual(['a 1 0'])
    expect(at(grid.place([card('a', 'small', 0, 12)]))).toEqual(['a 0 0'])
  })

  it('lets a moved card go first, and the cards under it give way', () => {
    const placed = grid.place([card('a', 'small'), card('b', 'small'), card('c', 'square', 2)])
    expect(at(grid.moved('c', { row: 0, column: 0 }, 'square', placed))).toEqual(['a 0 2', 'b 0 3', 'c 0 0'])
  })

  it('shrinks a card to the hole it is dropped in, but not over a taken cell or where it fits', () => {
    const sizes = ['small', 'wide', 'square', 'strip', 'large'] as const
    const sizeAt = (...others: Card[]) => grid.fitting('square', { row: 0, column: 0 }, grid.place(others), sizes)
    expect([sizeAt(card('a', 'wide', 0, 2), card('b', 'strip', 1)), sizeAt(), sizeAt(card('a', 'small', 0))]).toEqual(['wide', 'square', 'square'])
  })

  it('finds the nearest card in a direction', () => {
    const placed = grid.place([card('a', 'wide'), card('b', 'small'), card('c', 'small'), card('d', 'strip')])
    expect([grid.next('a', { dx: 1, dy: 0 }, placed), grid.next('c', { dx: -1, dy: 0 }, placed), grid.next('b', { dx: 0, dy: 1 }, placed)]).toEqual(['b', 'b', 'd'])
  })

  it('goes round from the last card of a line to its first, as the app does', () => {
    const placed = grid.place([card('a', 'wide'), card('b', 'small'), card('c', 'small'), card('d', 'strip')])
    expect([grid.next('d', { dx: 0, dy: 1 }, placed), grid.next('a', { dx: 0, dy: -1 }, placed), grid.next('c', { dx: 1, dy: 0 }, placed), grid.next('a', { dx: -1, dy: 0 }, placed)]).toEqual(['a', 'd', 'a', 'c'])
    expect(grid.next('d', { dx: 1, dy: 0 }, placed)).toBeUndefined()
  })
})

it('gives a board the columns that fit its window, and no more than fill two rows', () => {
  expect([390, 700, 1000, 1280].map((width) => columnsFor(width, 60))).toEqual([4, 8, 12, 16])
  expect([columnsFor(1280, 6), columnsFor(1280, 14), columnsFor(300, 60)]).toEqual([4, 8, 4])
})
