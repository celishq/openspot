import { describe, expect, it } from 'vitest'
import { iconName, iconSVG, unknownIcons } from '../../src/frame/html/icons.ts'

describe('icons', () => {
  it('draws a Lucide icon for an SF Symbol name', () => {
    expect(iconName('cup.and.saucer.fill')).toBe('coffee')
    expect(iconSVG('calendar')).toMatch(/^<svg class="lucide lucide-calendar"/)
  })

  it('draws a file by its kind for a path', () => {
    expect(iconName('/Users/you/Documents/Budget 2026.numbers')).toBe('sheet')
    expect(iconName('/Users/you/Developer/dotfiles')).toBe('folder')
  })

  it('draws a plain shape for an unknown name and keeps the name to warn about', () => {
    expect(iconName('no.such.symbol')).toBe('circle-dot')
    expect(unknownIcons.has('no.such.symbol')).toBe(true)
  })
})
