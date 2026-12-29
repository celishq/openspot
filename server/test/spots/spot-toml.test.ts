import { expect, it } from 'vitest'
import { SpotToml } from '../../src/spots/spot-toml.ts'

it('says the sizes of its card, its own first: every one after a name, only those of a list, and none when it names none', () => {
  const sizes = (size: string) => new SpotToml(`title = "A"\n${size}\nmain = "a.js"\n`).sizes
  expect(sizes('size = "square"')).toEqual(['square', 'small', 'wide', 'strip', 'large'])
  expect(sizes('size = ["strip", "small"]')).toEqual(['strip', 'small'])
  expect([sizes(''), sizes('size = "huge"')]).toEqual([undefined, undefined])
})
