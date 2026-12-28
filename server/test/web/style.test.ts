import { describe, expect, it } from 'vitest'
import { resolved, style } from '../../src/web/draw/style.ts'

describe('style', () => {
  it('reads the classes the app knows, and keeps the others as unknown', () => {
    const read = style('flex flex-row gap-part p-2 w-1/2 font-title bg-current/40 nope wide:grow')
    expect(read.base).toMatchObject({ hidden: false, arrangement: 'row', columnGap: 'part', rowGap: 'part', width: { share: 0.5 }, font: 'title', fill: { current: 0.4 } })
    expect(read.base.padding).toEqual({ top: { steps: 2 }, right: { steps: 2 }, bottom: { steps: 2 }, left: { steps: 2 } })
    expect(read.unknown).toEqual(['nope'])
  })

  it('reads the inner gap, the subheading font and the menu bar place of the app', () => {
    const read = style('gap-inner font-subheading menubar:hidden')
    expect(read.base).toMatchObject({ columnGap: 'part', rowGap: 'part', font: 'lead' })
    expect(read.unknown).toEqual([])
    expect(resolved(read, new Set(['menubar'])).hidden).toBe(true)
  })

  it('reads the section gap of the app as the group gap', () => {
    expect(style('gap-section py-section').base).toMatchObject({ columnGap: 'group', rowGap: 'group', padding: { top: 'group', bottom: 'group' } })
  })

  it('refuses a step the scale has not, a count past 12 and an opacity off the 5s', () => {
    expect(style('gap-13 grid-cols-13 opacity-42 unknown:flex').unknown).toEqual(['gap-13', 'grid-cols-13', 'opacity-42', 'unknown:flex'])
  })

  it('applies a variant only where all its prefixes hold, the more specific over the less', () => {
    const read = style('hidden card:flex card:wide:hidden')
    expect(resolved(read, new Set(['sheet'])).hidden).toBe(true)
    expect(resolved(read, new Set(['card', 'small'])).hidden).toBe(false)
    expect(resolved(read, new Set(['card', 'wide'])).hidden).toBe(true)
  })
})
