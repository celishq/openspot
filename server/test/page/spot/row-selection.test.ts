import { describe, expect, it } from 'vitest'
import { value } from '../../../src/frame/blocks.ts'
import { Frame } from '../../../src/frame/frame.ts'
import { RowSelection } from '../../../src/page/spot/row-selection.ts'

const rows = (...titles: [string, string][]) => new Frame(`frame=\n\nbox=a\nrole=list\nselect=many\n${titles.map(([name, title]) => `\nitem=${name}\nparent=a\ntitle=${title}\n`).join('')}`).selectable
const titles = ({ blocks }: RowSelection) => blocks.map((block) => value(block, 'title'))

describe('the selected rows of a list that is read again', () => {
  const selected = () => {
    const selection = new RowSelection()
    selection.add(rows(['1', 'Paid'], ['2', 'Paid']))
    return selection
  }

  it('say what they say now, and leave with a row that is gone', () => {
    const selection = selected()
    selection.meet(rows(['1', 'Refunded'], ['3', 'Paid']), true)
    expect(titles(selection)).toEqual(['Refunded'])
  })

  it('stay while a search or a list that goes on hides them', () => {
    const selection = selected()
    selection.meet(rows(['1', 'Refunded']), false)
    expect(titles(selection)).toEqual(['Refunded', 'Paid'])
  })
})
