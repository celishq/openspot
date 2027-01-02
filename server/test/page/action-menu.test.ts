import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { ActionMenu, type MenuLine } from '../../src/page/acts/action-menu.ts'

const cases: { actions: { title: string; code: string; pattern?: string; isRequired?: boolean }[]; rare: string[]; menus: { typed: string; shows: string[] }[]; numbers: { of: string; typed: string; shows: string[]; says?: string }[] } = JSON.parse(readFileSync(new URL('./fixture/menus.json', import.meta.url), 'utf8'))

const ran: string[] = []
const line = (label: string, code?: string, pattern?: string, isRequired?: boolean): MenuLine => ({ label, code, run: () => ran.push(label), ...(pattern === undefined ? {} : { number: { pattern: pattern || undefined, isOnly: true, isRequired, run: (value) => ran.push(`${label} ${value}`) } }) })
const LINES = [...cases.actions.map(({ title, code, pattern, isRequired }) => line(title, code, pattern, isRequired)), ...cases.rare.map((title) => ({ ...line(title), isRare: true }))]
const menu = new ActionMenu(LINES)
const shown = (text: string) => menu.typed(text).shown.map(({ label, code }) => (code ? `${label} (${code})` : label))

describe('what a menu shows', () => {
  it.each(cases.menus)('for “$typed”', ({ typed, shows }) => expect(shown(typed)).toEqual(shows))

  it.each(cases.numbers)('for “$typed” as the number of $of', ({ of, typed, shows, says }) => {
    const asking = menu.asking(LINES.find(({ label }) => label === of)!).typed(typed)
    expect(asking.shown.map(({ label, code }) => `${label} (${code})`)).toEqual(shows)
    if (says) expect(asking.miss).toBe(says)
  })

  it('finds each line with a word that starts as typed', () => {
    expect(shown('cap')).toEqual(['Bid Cap… (BC)', 'Lowest Cap (LC)'])
  })

  it('puts the line of the code before the others', () => {
    expect(shown('b')).toEqual(['Campaign Budget… (B)', 'Bid Cap… (BC)', 'Target ROAS… (BC)', 'Sort by Spend'])
  })

  it('shows its rare lines when it has no other', () => {
    expect(new ActionMenu([{ ...line('Sort by Spend'), isRare: true }]).shown.map(({ label }) => label)).toEqual(['Sort by Spend'])
  })

  it('runs a line with the number typed for it', () => {
    menu.typed('BC=75').shown[0].run()
    expect(ran).toEqual(['Bid Cap… 75'])
  })

  it('has a search only where typing finds more', () => {
    expect(menu.isSearched).toBe(true)
    expect(new ActionMenu([line('Open'), line('Trash')]).isSearched).toBe(false)
  })
})
