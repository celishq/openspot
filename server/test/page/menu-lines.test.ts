import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { isSearched, linesFor, type MenuLine, missOf } from '../../src/page/acts/menu-lines.ts'

const cases: { actions: { title: string; code: string; pattern?: string }[]; rare: string[]; menus: { typed: string; shows: string[] }[]; numbers: { of: string; typed: string; shows: string[]; says?: string }[] } = JSON.parse(readFileSync(new URL('./fixture/menus.json', import.meta.url), 'utf8'))

const ran: string[] = []
const line = (label: string, code?: string, pattern?: string): MenuLine => ({ label, code, run: () => ran.push(label), ...(pattern === undefined ? {} : { asks: { pattern: pattern || undefined, run: (value) => ran.push(`${label} ${value}`) } }) })
const LINES = [...cases.actions.map(({ title, code, pattern }) => line(title, code, pattern)), ...cases.rare.map((title) => ({ ...line(title), isRare: true }))]
const shown = (query: string) => linesFor(LINES, query).map(({ label, code }) => (code ? `${label} (${code})` : label))

describe('what a menu shows', () => {
  it.each(cases.menus)('for “$typed”', ({ typed, shows }) => expect(shown(typed)).toEqual(shows))

  it.each(cases.numbers)('for “$typed” as the number of $of', ({ of, typed, shows, says }) => {
    const asking = LINES.find(({ label }) => label === of)
    const all = linesFor(LINES, typed, asking)
    expect(all.map(({ label, code }) => `${label} (${code})`)).toEqual(shows)
    if (says) expect(missOf(typed, asking)).toBe(says)
  })

  it('finds each line with a word that starts as typed', () => {
    expect(shown('cap')).toEqual(['Bid Cap… (BC)', 'Lowest Cap (LC)'])
  })

  it('puts the line of the code before the others', () => {
    expect(shown('b')).toEqual(['Campaign Budget… (B)', 'Bid Cap… (BC)', 'Target ROAS… (BC)', 'Sort by Spend'])
  })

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
