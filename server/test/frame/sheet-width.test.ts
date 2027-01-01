import { describe, expect, it } from 'vitest'
import { Frame } from '../../src/frame/frame.ts'
import { tableWidths } from '../../src/page/sizes.ts'

const frame = (root: string, list = '') => new Frame(`frame=\n${root}\nbox=a\nrole=list\ncolumn.id=Order\n${list}\nitem=1\nparent=a\ndata.id=1\n`)

describe('the width that a frame asks for', () => {
  it('is a count of cells, or the whole window', () => {
    expect(['4', '16', 'full', '3', '17', '8.5', 'wide'].map((width) => frame(`width=${width}\n`).width)).toEqual([4, 16, 'full', undefined, undefined, undefined, undefined])
  })

  it('is the only one that a sheet takes, and never more than the window has', () => {
    expect([tableWidths(1440), tableWidths(1000), tableWidths(1440, 8), tableWidths(1440, 'full'), tableWidths(500, 8)]).toEqual([[889, 1189, 1408], [889, 968], [589], [1408], [468]])
  })
})

describe('the mistakes of a frame', () => {
  it('are the values that no page knows', () => {
    expect(frame('width=wide\n', 'select=all\nfixed=total\n').mistakes).toEqual(['select takes many, and got all.', 'fixed takes the key of a column of the list, and got total.', 'width takes 4 to 16 or full, and got wide.'])
    expect(frame('width=8\n', 'select=many\nfixed=id\n').mistakes).toEqual([])
  })
})
