import { expect, it } from 'vitest'
import { Frame } from '../../src/frame/frame.ts'
import { id, value } from '../../src/frame/blocks.ts'

const names = (frame: Frame) => frame.tree.rows.map(({ block }) => id(block))

it('puts the next rows after its own, and keeps its title', () => {
  const next = new Frame('frame=\ntitle=Orders\n\nitem=1\n\nitem=2\n').followed('frame=\ntitle=More\n\nitem=3\ntitle=a\\nb\n')
  expect(names(next)).toEqual(['1', '2', '3'])
  expect(next.tree.root && value(next.tree.root, 'title')).toBe('Orders')
  expect(next.tree.rows[2].block.fields[1]).toEqual({ key: 'title', value: 'a\nb' })
})

it('puts them in the list of a sheet with a layout', () => {
  expect(names(new Frame('frame=\nclass=gap-inner\n\ntext=all\nvalue=All\n\nbox=orders\nrole=list\n\nitem=1\nparent=orders\n').followed('item=2\n'))).toEqual(['1', '2'])
})

it('stays as it is when there are none', () => {
  const frame = new Frame('item=1\n')
  expect(frame.followed('frame=\n')).toBe(frame)
})
