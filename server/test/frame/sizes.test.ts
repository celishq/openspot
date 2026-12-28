import { readFileSync } from 'node:fs'
import { expect, it } from 'vitest'
import { LENGTH_NAMES, lengthOf } from '../../src/frame/html/sizes.ts'

it('states each length as frame.css does', () => {
  const css = readFileSync(new URL('../../src/frame/html/frame.css', import.meta.url), 'utf8')
  const stated = LENGTH_NAMES.map((name) => [name, Number(new RegExp(`--f-${name}:\\s*([\\d.]+)px;`).exec(css)?.[1])])
  expect(stated).toEqual(LENGTH_NAMES.map((name) => [name, lengthOf(name)]))
})
