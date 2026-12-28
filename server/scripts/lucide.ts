import { readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { LUCIDE_NAMES } from '../src/frame/html/icons.ts'

const folder = join(dirname(createRequire(import.meta.url).resolve('lucide-static/package.json')), 'icons')

const svgOf = (name: string) =>
  readFileSync(join(folder, `${name}.svg`), 'utf8').replace(/<!--.*?-->\s*/s, '').replace(/\s*width="24"\s*height="24"/, '').replace(/\n\s*/g, ' ').trim()

writeFileSync(new URL('../src/frame/html/lucide.ts', import.meta.url), [
  '/** The SVG of each Lucide icon that a frame may draw, from lucide-static. `npm run icons` writes this file. @license ISC, Copyright (c) 2026 Lucide Icons and Contributors */',
  'export const LUCIDE: Record<string, string> = {',
  ...LUCIDE_NAMES.map((name) => `  '${name}': '${svgOf(name)}',`),
  '}',
  '',
].join('\n'))
