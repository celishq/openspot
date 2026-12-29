import { mkdirSync, readdirSync, readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { webkit } from 'playwright'
import { CSS } from '../../src/page/assets.ts'
import { Frame } from '../../src/frame/frame.ts'
import { form, sheet } from '../../src/frame/html/sheet.ts'

/** Draws each sample frame of the app in WebKit, on one picture a theme, in .temp/. */
const folder = new URL('../frame/samples/', import.meta.url)
const out = fileURLToPath(new URL('../../.temp/', import.meta.url))
const names = readdirSync(folder)
if (!names.length) throw new Error('There is no sample frame to draw.')
mkdirSync(out, { recursive: true })
const drawn = names.map((name) => {
  const frame = new Frame(readFileSync(new URL(name, folder), 'utf8'))
  return `<figure style="margin:0;width:330px;break-inside:avoid;padding-bottom:16px"><figcaption>${name}</figcaption><section class="f-surface w-sheet">${frame.isForm ? form(frame) : sheet(frame)}</section></figure>`
})
const browser = await webkit.launch()
for (const colorScheme of ['dark', 'light'] as const) {
  const page = await browser.newPage({ viewport: { width: 1420, height: 900 }, colorScheme })
  await page.setContent(`<!doctype html><style>${CSS.text}</style><body class="f-stage"><div style="columns:4;column-gap:20px;padding:16px">${drawn.join('')}</div></body>`)
  await page.screenshot({ path: `${out}frames-${colorScheme}.png`, fullPage: true })
}
await browser.close()
console.info(`Drew ${names.length} frames in ${out}`)
