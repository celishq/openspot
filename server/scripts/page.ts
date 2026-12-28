import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'

const web = new URL('../src/web/', import.meta.url)
const read = (path: string) => readFileSync(new URL(path, web), 'utf8')

const { outputFiles } = await build({ entryPoints: [fileURLToPath(new URL('page/page.ts', web))], bundle: true, minify: true, format: 'esm', target: 'es2022', write: false })

writeFileSync(new URL('assets.ts', web), [
  '/** The files of the page, as the server serves them. `npm run page` writes this file. */',
  `export const HTML = ${JSON.stringify(read('page/page.html'))}`,
  `export const CSS = ${JSON.stringify(`${read('draw/frame.css')}\n${read('page/page.css')}`)}`,
  `export const JS = ${JSON.stringify(outputFiles[0].text)}`,
  '',
].join('\n'))
