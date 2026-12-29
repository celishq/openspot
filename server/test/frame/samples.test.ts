import { readdirSync, readFileSync } from 'node:fs'
import { expect, it } from 'vitest'
import { blocks, value, word } from '../../src/frame/blocks.ts'
import { Frame } from '../../src/frame/frame.ts'
import { form, sheet } from '../../src/frame/html/sheet.ts'
import { readFrame } from '../../src/frame/tree.ts'

const folder = new URL('samples/', import.meta.url)
const frames = readdirSync(folder).filter((name) => name.endsWith('.frame')).map((name) => [name, readFileSync(new URL(name, folder), 'utf8')] as const)

const plain = (html: string) => html.replace(/<[^>]*>/g, ' ').replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')

it('has the sample frames of the app to draw', () => {
  console.info(`${frames.length} sample frames`)
  expect(frames.length).toBeGreaterThan(20)
})

it.each(frames)('draws every item of %s, each field as a control, and reads each class', (_, text) => {
  const drawn = text.startsWith('form=') ? form(new Frame(text)) : sheet(new Frame(text))
  const read = blocks(text)
  const items = read.filter((block) => word(block) === 'item' && !(value(block, 'class') ?? '').includes('hidden')).map((block) => value(block, 'title')).filter((title) => title !== undefined)
  for (const title of items) expect(plain(drawn)).toContain(title)
  const fields = read.filter((block) => word(block) === 'field' && value(block, 'variant') !== 'search' && !(value(block, 'class') ?? '').includes('hidden')).map((block) => block.fields[0].value)
  for (const field of fields) expect(drawn).toContain(`data-field="${field}"`)
  expect(readFrame(text).faults.filter((fault) => fault.includes('class'))).toEqual([])
})
