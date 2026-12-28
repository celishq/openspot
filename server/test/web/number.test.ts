import { describe, expect, it } from 'vitest'
import { blocks, grouped } from '../../src/web/draw/blocks.ts'
import { reading } from '../../src/web/draw/number.ts'

const read = (text: string) => reading(grouped(blocks(text))[0])

describe('reading', () => {
  it('shows a number with its unit, a space before a unit of letters', () => {
    expect(read('number=n\nvalue=42\nunit=%')).toMatchObject({ text: '42%', look: 'stat' })
    expect(read('number=n\nvalue=3\nunit=GB').text).toBe('3 GB')
  })

  it('splits a number of several values into shares of their sum, or of its max', () => {
    const summed = read('number=n\nvalue=1,3')
    expect(summed.text).toBe('4')
    expect(summed.parts.map((part) => part.share)).toEqual([0.25, 0.75])
    expect(summed.fill).toBe(1)
    expect(read('number=n\nvalue=1,3\nmax=8').parts.map((part) => part.share)).toEqual([0.125, 0.375])
  })

  it('scales the points of a series to its largest, and shows its last', () => {
    expect(read('series=s\nvalue=1,2,4')).toMatchObject({ text: '4', scaled: [0.25, 0.5, 1], series: true, parts: [] })
  })
})
