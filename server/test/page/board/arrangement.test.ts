import { expect, it } from 'vitest'
import { Arrangement } from '../../../src/page/board/arrangement.ts'
import type { RemoteSpot } from '../../../src/page/remote-spot.ts'

const spot = (id: string, ...sizes: RemoteSpot['sizes']): RemoteSpot => ({ id, title: id, detail: '', icon: '', isSearched: false, sizes: sizes.length ? sizes : ['small', 'wide'] })
const spots = [spot('a'), spot('b'), spot('c')]
const cells = (arrangement: Arrangement, of = spots, columns = 4) => arrangement.place(of, columns).map(({ id, size, row, column }) => `${id} ${size} ${row} ${column}`)

it('shows every spot in the order of the server at its own size, until the person changes it', () => {
  expect(cells(new Arrangement())).toEqual(['a small 0 0', 'b small 0 1', 'c small 0 2'])
  expect(cells(new Arrangement().hide('a'))).toEqual(['b small 0 0', 'c small 0 1'])
  expect(cells(new Arrangement().hide('a').show('a'))).toEqual(cells(new Arrangement()))
})

it('keeps the places of one width apart from those of another, and a size for all', () => {
  const start = new Arrangement()
  const moved = start.sized('a', 'wide').placed(4, [{ id: 'a', row: 1, column: 0, size: 'wide' }, ...start.place(spots, 4).slice(1)])
  expect(cells(moved)).toEqual(['a wide 1 0', 'b small 0 1', 'c small 0 2'])
  expect(cells(moved, spots, 8)).toEqual(['a wide 0 0', 'b small 0 2', 'c small 0 3'])
})

it('gives a new spot a free place, and forgets nothing of the others when one is gone', () => {
  const moved = new Arrangement().placed(4, new Arrangement().place(spots, 4))
  expect(cells(moved, [spot('n'), ...spots])).toEqual(['n small 0 3', 'a small 0 0', 'b small 0 1', 'c small 0 2'])
  expect(cells(moved, [spots[2]])).toEqual(['c small 0 2'])
})

it('reads back what it wrote, and is the server\'s own board when that is broken or a size is no longer offered', () => {
  const kept = new Arrangement().hide('b').sized('a', 'wide').placed(4, [{ id: 'a', row: 2, column: 1, size: 'wide' }])
  expect(cells(Arrangement.read(kept.text))).toEqual(cells(kept))
  for (const broken of [null, '', '{', '[]', '{"hidden":4,"sizes":{"a":"huge"},"places":{"4":{"a":["x",-1]}}}']) expect(cells(Arrangement.read(broken))).toEqual(cells(new Arrangement()))
  expect(cells(kept, [spot('a', 'strip', 'large')])).toEqual(['a strip 3 0'])
  expect([new Arrangement().isEmpty, kept.isEmpty, new Arrangement().hide('b').show('b').isEmpty]).toEqual([true, false, true])
})
