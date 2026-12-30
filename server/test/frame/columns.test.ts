import { describe, expect, it } from 'vitest'
import { Frame } from '../../src/frame/frame.ts'
import { sheet } from '../../src/frame/html/sheet.ts'
import { ColumnWidths } from '../../src/page/spot/column-widths.ts'

const BOX = 'frame=\n\nbox=orders\nrole=list\ncolumn.id=Order\ncolumn.customer=Customer\ncolumn.status=Status\ncolumn.total=Total\ncolumn.country=Country\nnumbers=total\n'
const ROWS = '\nitem=1\nparent=orders\ntitle=#1 · Alice\ndetail=Paid\ndata.id=#1\ndata.customer=Alice\ndata.status=Paid\ndata.total=$9\ndata.country=Japan\n\nitem=add\nparent=orders\ntitle=Add an order\npin=top\n'
const frameOf = (keys = '') => new Frame(`${BOX}${keys}${ROWS}`)
const widths = (perLetter = 10) => new ColumnWidths((text) => text.length * perLetter)
const tableOf = (frame: Frame, width: number, of = widths()) => of.table(frame.columns!, frame.laid.rows, width)

describe('the columns of a list', () => {
  it('are those its box names, in its order, with its numbers', () => {
    expect(frameOf().columns?.all).toEqual([
      { key: 'id', title: 'Order', isNumber: false }, { key: 'customer', title: 'Customer', isNumber: false }, { key: 'status', title: 'Status', isNumber: false },
      { key: 'total', title: 'Total', isNumber: true }, { key: 'country', title: 'Country', isNumber: false },
    ])
    expect(new Frame('frame=\n\nbox=a\nrole=list\n\nitem=b\nparent=a\n').columns).toBeUndefined()
  })

  it('are left to a plain list where the list is one part of a wider layout', () => {
    expect(new Frame('frame=\n\nbox=row\nclass=flex-row\n\nbox=a\nrole=list\nparent=row\ncolumn.id=Order\n').columns).toBeUndefined()
  })

  it.each([
    ['total', undefined, '-total'], ['customer', undefined, 'customer'], ['total', '-total', 'total'], ['total', 'total', '-total'], ['customer', 'customer', '-customer'], ['customer', '-total', 'customer'],
  ])('sorts by %s after %s as %s', (key, sort, next) => {
    expect(frameOf(sort ? `sort=${sort}\n` : 'sort=\n').columns?.sorted(key).text).toBe(next)
  })
})

describe('a table', () => {
  it('has as many columns as fit, and is a plain list when fewer than four do', () => {
    const count = (width: number) => tableOf(frameOf(), width)?.columns.length
    expect([count(1000), count(52 + 50 + 80 + 60 + 50 + 70 + 4 * 14), count(52 + 50 + 80 + 60 + 50 + 70 + 4 * 14 - 1), count(52 + 50 + 80 + 60 + 50 + 3 * 14 - 1)]).toEqual([5, 5, 4, undefined])
  })

  it('is one with fewer columns when its list has no more', () => {
    expect(tableOf(new Frame('frame=\n\nbox=a\nrole=list\ncolumn.id=Order\n\nitem=1\nparent=a\ndata.id=1\n'), 300)?.columns.length).toBe(1)
  })

  it('keeps the width of a column when the rows that need it leave', () => {
    const kept = widths()
    const wide = tableOf(frameOf(), 1000, kept)
    const searched = new Frame(`${BOX}\nitem=2\nparent=orders\ndata.customer=Al\n`)
    expect(tableOf(searched, 1000, kept)?.template).toBe(wide?.template)
  })

  it('shows its titles and cells in place of the title and the detail of a row', () => {
    const frame = frameOf('sort=-total\n')
    const drawn = sheet(frame, { table: tableOf(frame, 1000) })
    expect(drawn).toContain('data-sort="total" aria-label="Sort by Total, descending">Total ↓</button>')
    expect(drawn).toContain('<span class="w-cell w-number w-quiet">$9</span>')
    expect(drawn).toContain('<span class="w-cell w-whole">Add an order</span>')
    expect(drawn).not.toContain('#1 · Alice')
  })

  it('has titles that nobody can press when its spot does not say how it is sorted', () => {
    const frame = frameOf()
    expect(sheet(frame, { table: tableOf(frame, 1000) })).not.toContain('data-sort')
  })

  it('is a plain list with its first number at the end of each row where it does not fit', () => {
    const drawn = sheet(frameOf())
    expect(drawn).toContain('#1 · Alice')
    expect(drawn).toContain('<span class="w-amount">$9</span>')
    expect(drawn).not.toContain('w-titles')
  })
})
