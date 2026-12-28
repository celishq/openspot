import { describe, expect, it } from 'vitest'
import { blocks, grouped, patched } from '../../src/web/draw/blocks.ts'

describe('blocks', () => {
  it('splits a frame into blocks at blank lines, with key=value fields', () => {
    const read = blocks('frame=\nclass=gap-part\n\ntext=a\ntitle=One = two\n')
    expect(read.map((block) => block.fields)).toEqual([
      [{ key: 'frame', value: '' }, { key: 'class', value: 'gap-part' }],
      [{ key: 'text', value: 'a' }, { key: 'title', value: 'One = two' }],
    ])
  })

  it('reads \\n as a new line and \\\\ as a backslash in a value', () => {
    expect(blocks('text=a\ntitle=one\\ntwo \\\\ three').at(0)?.fields[1].value).toBe('one\ntwo \\ three')
  })

  it('puts the options of a choice and the parts of a number inside it', () => {
    const read = grouped(blocks('choice=c\n\noption=a\n\noption=b\n\nnumber=n\n\npart=x\n\ntext=t'))
    expect(read.map((block) => [block.fields[0].key, block.children.length])).toEqual([['choice', 2], ['number', 1], ['text', 0]])
  })

  it('lets a later block with the same id change the fields of the first', () => {
    const read = patched(blocks('text=a\ntitle=One\ndetail=Keep\n\ntext=a\ntitle=Two'))
    expect(read).toHaveLength(1)
    expect(read[0].fields).toEqual([{ key: 'text', value: 'a' }, { key: 'title', value: 'Two' }, { key: 'detail', value: 'Keep' }])
  })
})
