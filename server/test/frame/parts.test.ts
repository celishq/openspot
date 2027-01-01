import { readFileSync } from 'node:fs'
import { expect, it } from 'vitest'
import { value } from '../../src/frame/blocks.ts'
import { Frame } from '../../src/frame/frame.ts'

/** What a page that comes in parts shows, as the Mac app reads it too. */
const { cases }: { cases: { name: string; shown: string | null; comes: string; rows: string[] }[] } = JSON.parse(readFileSync(new URL('./fixture/parts.json', import.meta.url), 'utf8'))

it.each(cases)('$name', ({ shown, comes, rows }) => {
  const frame = shown === null ? new Frame(comes) : new Frame(shown).refreshed(comes)
  expect(frame.tree.rows.map(({ block }) => value(block, 'title'))).toEqual(rows)
})

it('takes no selection in a grid, and says so', () => {
  const grid = new Frame('frame=\n\nbox=all\nrole=list\nselect=many\nclass=grid grid-cols-3\n\nitem=a\nparent=all\ntitle=A\n')
  expect(grid.selects).toBe(false)
  expect(grid.mistakes).toEqual(['select needs a list with no grid, whose items can show a circle.'])
})
