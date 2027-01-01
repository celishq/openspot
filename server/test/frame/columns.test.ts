import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { Frame } from '../../src/frame/frame.ts'
import { sheet } from '../../src/frame/html/sheet.ts'
import { Sort } from '../../src/frame/sort.ts'
import { ColumnWidths } from '../../src/page/spot/column-widths.ts'
import { TableLayout } from '../../src/page/spot/table-layout.ts'

/** The room between a sheet and its list, at both sides. */
const SHEET_SIDES = 26
const cases: { sorts: { key: string; printed: string; asked?: string; next: string }[]; fits: { columns: number; width: number; shown: number; lies?: string }[] } = JSON.parse(readFileSync(new URL('./fixture/tables.json', import.meta.url), 'utf8'))

const BOX = 'frame=\n\nbox=orders\nrole=list\ncolumn.id=Order\ncolumn.customer=Customer\ncolumn.status=Status\ncolumn.total=Total\ncolumn.country=Country\nnumbers=total\n'
const ROWS = '\nitem=1\nparent=orders\ntitle=#1 · Alice\ndetail=Paid\ndata.id=#1\ndata.customer=Alice\ndata.status=Paid\ndata.total=$9\ndata.country=Japan\n\nitem=add\nparent=orders\ntitle=Add an order\npin=top\n'
const frameOf = (keys = '') => new Frame(`${BOX}${keys}${ROWS}`)
const widths = (perLetter = 10) => new ColumnWidths((text) => text.length * perLetter)
const tableOf = ({ columns, laid }: Frame, width: number, of = widths()) => {
  if (!columns) return undefined
  of.read(columns.all, laid.rows)
  return new TableLayout(columns, of).table([width])
}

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

  it.each(cases.sorts)('sort by $key after $printed and $asked as $next', ({ key, printed, asked, next }) => {
    expect(frameOf(`sort=${printed}\n`).columns?.sorted(key, asked === undefined ? undefined : new Sort(asked)).text).toBe(next)
  })
})

describe('a table', () => {
  it.each(cases.fits)('is a table of all $columns columns when $shown fit in a list $width wide', ({ columns, width, shown, lies }) => {
    const frame = columns === 5 ? frameOf() : new Frame('frame=\n\nbox=a\nrole=list\ncolumn.id=Order\n\nitem=1\nparent=a\ndata.id=1\n')
    const table = tableOf(frame, width + SHEET_SIDES)
    expect(table?.columns.length ?? 0).toBe(shown ? columns : 0)
    expect(table && (table.scrolls ? 'scrolls' : table.isTight ? 'tight' : 'roomy')).toBe(lies)
  })

  it('takes the first width that its columns fit, and the last when they fit none', () => {
    const { columns, laid } = frameOf('numbers=id\nnumbers=customer\nnumbers=status\nnumbers=country\n')
    const of = widths(30)
    of.read(columns!.all, laid.rows)
    const layout = new TableLayout(columns!, of)
    expect([[889, 1189, 1500], [889, 1000, 1500], [850, 900]].map((each) => layout.table(each)?.width)).toEqual([1189, 1500, 900])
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
