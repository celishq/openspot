import { describe, expect, it } from 'vitest'
import { list } from '../../src/frame/html/list.ts'
import { readFrame } from '../../src/frame/tree.ts'

const rows = (text: string) => readFrame(`frame=\n\n${text}`).rows
const live = { query: '' }

describe('a list', () => {
  const cases: [string, string, string][] = [
    ['an item that is checked', 'item=a\ntitle=Low\nchecked=true\n', '<span class="f-check">✓</span>'],
    ['a number in its tone', 'number=n\ntitle=CPU\nvalue=42\nunit=%\ntone=bad\n', '<span class="f-value" style="color:var(--f-bad)">42%</span>'],
    ['the bars of a series', 'number=n\nvariant=series\nvalue=1,2\n', 'f-row-trend'],
    ['a text by its value', 'text=t\nvalue=Holiday\n', '<span class="f-title f-truncate">Holiday</span>'],
    ['an item with no title by its id', 'item=inbox\n', '<span class="f-title f-truncate">inbox</span>'],
    ['the dot of a colour', 'item=a\nicon=bell\ncolor=good\n', 'f-tone-dot'],
  ]
  it.each(cases)('draws %s, still and live', (_, text, drawn) => {
    expect(list(rows(text))).toContain(drawn)
    expect(list(rows(text), live)).toContain(drawn)
  })

  it('sets the rows pinned to the bottom apart, and keeps them in a search', () => {
    const text = 'item=a\n\nitem=b\n\nitem=add\npin=bottom\n'
    expect(list(rows(text))).toMatch(/>b<.*f-pin-rule.*>add</)
    expect(list(rows(text), { ...live, query: 'a' })).toMatch(/>a<.*f-pin-rule.*>add</)
    expect(list(rows(text), { ...live, query: 'zz' })).not.toContain('f-pin-rule')
  })

  it('shows every row that its spot found, though none of them says why', () => {
    expect(list(rows('item=a\n'), { query: 'maria@example.com', findsRows: true })).toContain('>a<')
    expect(list(rows('item=a\n'), { query: 'maria@example.com' })).not.toContain('>a<')
  })

  it('can be pressed only when it is live', () => {
    expect(list(rows('item=a\n'))).not.toContain('<button')
    expect(list(rows('item=a\n'), live)).toContain('data-press="a"')
  })
})
