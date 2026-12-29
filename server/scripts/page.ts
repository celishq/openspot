import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'
import { STYLES } from './styles.ts'

const src = new URL('../src/', import.meta.url)
const read = (path: string) => readFileSync(new URL(path, src), 'utf8')

const { outputFiles } = await build({ entryPoints: [fileURLToPath(new URL('page/page.ts', src))], bundle: true, minify: true, format: 'esm', target: 'es2022', write: false })

writeFileSync(new URL('page/assets.ts', src), [
  '/** The files of the page, as the server serves them. `npm run page` writes this file. */',
  `export const HTML = ${JSON.stringify(read('page/page.html'))}`,
  `export const CSS = ${JSON.stringify(STYLES.map(read).join('\n'))}`,
  `export const JS = ${JSON.stringify(outputFiles[0].text)}`,
  '',
].join('\n'))
