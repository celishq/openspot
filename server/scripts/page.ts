import { createHash } from 'node:crypto'
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'
import { STYLES } from './styles.ts'

const src = new URL('../src/', import.meta.url)
const read = (path: string) => readFileSync(new URL(path, src), 'utf8')

const { outputFiles } = await build({ entryPoints: [fileURLToPath(new URL('page/page.ts', src))], bundle: true, minify: true, format: 'esm', target: 'es2022', write: false })

const files = { HTML: read('page/page.html'), CSS: STYLES.map(read).join('\n'), JS: outputFiles[0].text }
const tag = (text: string) => createHash('sha256').update(text).digest('hex').slice(0, 16)

writeFileSync(new URL('page/assets.ts', src), [
  '/** The files of the page, as the server serves them, each with a tag that changes with it. `npm run page` writes this file. */',
  ...Object.entries(files).map(([name, text]) => `export const ${name} = { text: ${JSON.stringify(text)}, tag: '"${tag(text)}"' }`),
  '',
].join('\n'))
