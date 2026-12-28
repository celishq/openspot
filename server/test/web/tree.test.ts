import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { drawsOn, readFrame } from '../../src/web/draw/tree.ts'

const agenda = readFileSync(new URL('fixture/agenda.frame', import.meta.url), 'utf8')

describe('readFrame', () => {
  it('places each part under its parent, and the rows of a list in the list', () => {
    const tree = readFrame(agenda)
    expect(tree.written).toBe(true)
    expect(tree.children).toContain('items')
    expect(tree.nodes.get('head')?.children).toContain('next')
    expect(tree.rows.length).toBeGreaterThan(3)
    expect(tree.faults).toEqual([])
  })

  it('draws on each card size a class names', () => {
    const tree = readFrame(agenda)
    expect((['small', 'wide', 'square', 'strip', 'large'] as const).filter((size) => drawsOn(tree, size)).length).toBeGreaterThan(0)
  })

  it('lists each item of a frame with no layout as a row, and draws on no card', () => {
    const tree = readFrame('item=a\ntitle=A\n\nitem=b\ntitle=B')
    expect(tree.written).toBe(false)
    expect(tree.rows.map((row) => row.block.fields[1].value)).toEqual(['A', 'B'])
    expect(drawsOn(tree, 'small')).toBe(false)
  })

  it('lists the text, number and switch parts of a frame with no layout as rows, and keeps its buttons and choices out', () => {
    const tree = readFrame('frame=\n\nbutton=b\ntitle=Go\n\ntext=t\ntitle=T\n\nswitch=s\ntitle=S\n\nchoice=c\ntitle=C')
    expect(tree.rows.map((row) => row.block.fields[0].value)).toEqual(['t', 's'])
    expect([...tree.nodes.keys()]).toEqual(['b', 'c'])
  })

  it('reports a word no part has and a class the app does not know', () => {
    const tree = readFrame('frame=\nclass=flex\n\nwidget=w\n\ntext=t\nclass=nope')
    expect(tree.faults).toEqual(['a block starts with a word no part has: widget', 'the part t has an unknown class: nope'])
  })

  it('starts the root at a form, as it does at a frame', () => {
    expect(readFrame('form=look\ntitle=Look\n\nfield=look\ntitle=Look').faults).toEqual([])
  })

  it('takes the words of the spot’s own views as parts', () => {
    expect(readFrame('frame=\nclass=flex\n\nchart=c', ['chart']).nodes.get('c')?.kind).toBe('chart')
  })
})

describe('drawsOn', () => {
  const sizes = (text: string) => (['small', 'wide', 'square', 'strip', 'large'] as const).filter((size) => drawsOn(readFrame(text), size))

  it('draws no card of a frame whose parts a card hides, or whose list is all it shows', () => {
    expect(sizes('frame=\nclass=gap-inner\n\nbox=b\nclass=card:hidden\n\ntext=t\nparent=b\nvalue=Hi\n')).toEqual([])
    expect(sizes('frame=\nclass=gap-inner\n\nbox=b\nclass=large:flex\n\nbox=l\nrole=list\n\ntext=t\nparent=l\nvalue=New\n\nitem=i\nparent=l\ntitle=A\n')).toEqual([])
  })

  it('draws the sizes that show a part', () => {
    expect(sizes('frame=\n\ntext=t\nclass=hidden square:flex large:flex\nvalue=Hi\n')).toEqual(['square', 'large'])
  })

  it('leaves out the search field, which the panel draws as its own', () => {
    const tree = readFrame('frame=\nclass=gap-inner\n\ntext=t\nclass=card:flex\nvalue=Hi\n\nfield=search\nvariant=search\nplaceholder=Search\n')
    expect([...tree.nodes.keys()]).toEqual(['t'])
    expect(tree.faults).toEqual([])
  })
})
