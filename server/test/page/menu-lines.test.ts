import { describe, expect, it } from 'vitest'
import { isSearched, linesFor, type MenuLine } from '../../src/page/acts/menu-lines.ts'

const ran: string[] = []
const line = (label: string, code?: string, pattern?: string): MenuLine => ({ label, code, run: () => ran.push(label), ...(pattern === undefined ? {} : { asks: { pattern: pattern || undefined, run: (value) => ran.push(`${label} ${value}`) } }) })
const LINES = [line('Bid Cap…', 'BC', '^[1-9]\\d*$'), line('Target ROAS…', 'BC', '^0?\\.\\d+$'), line('Lowest Cap', 'LC'), line('Campaign Budget…', 'B', ''), line('Stop', 'X'), { ...line('Sort by Spend'), isRare: true }]
const shown = (query: string) => linesFor(LINES, query).map(({ label, code }) => (code ? `${label} (${code})` : label))

describe('what a menu shows', () => {
  it.each([
    ['', ['Bid Cap… (BC)', 'Target ROAS… (BC)', 'Lowest Cap (LC)', 'Campaign Budget… (B)', 'Stop (X)']],
    ['75', ['Bid Cap 75 (BC=75)', 'Campaign Budget 75 (B=75)']],
    ['BC=75', ['Bid Cap 75 (BC=75)']],
    ['bc = .23', ['Target ROAS .23 (BC=.23)']],
    ['b=500', ['Campaign Budget 500 (B=500)']],
    ['bud 700', ['Campaign Budget 700 (B=700)']],
    ['cap', ['Bid Cap… (BC)', 'Lowest Cap (LC)']],
    ['b', ['Campaign Budget… (B)', 'Bid Cap… (BC)', 'Target ROAS… (BC)', 'Sort by Spend']],
    ['lc', ['Lowest Cap (LC)']],
    ['sort', ['Sort by Spend']],
    ['X=3', []],
    ['nothing', []],
  ])('for “%s”', (query, lines) => expect(shown(query)).toEqual(lines))

  it('shows its rare lines when it has no other', () => {
    expect(linesFor([{ ...line('Sort by Spend'), isRare: true }], '').map(({ label }) => label)).toEqual(['Sort by Spend'])
  })

  it('runs a line with the number typed for it', () => {
    linesFor(LINES, 'BC=75')[0].run()
    expect(ran).toEqual(['Bid Cap… 75'])
  })

  it('has a search only where typing finds more', () => {
    expect(isSearched(LINES)).toBe(true)
    expect(isSearched([line('Open'), line('Trash')])).toBe(false)
  })
})
