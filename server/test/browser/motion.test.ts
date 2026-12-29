import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Served } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

type Box = { x: number; y: number; width: number; height: number }
type Seen = { boxes: Box[]; isOver: boolean }

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))
const rows = Array.from({ length: 6 }, (_, at) => `item=${at}\ntitle=Row ${at}\n`).join('\n')
let takes = 0
const spot = (title: string): Served => ({ title, handlers: { show: async ({ 'openspot.event': event }) => { if (event === 'openspot.sheet.open') await pause(takes); return `frame=\n\n${rows}` } }, inputs: {}, settings: {}, bindings: {}, toml: `title = "${title}"\n`, sizes: ['wide'] })

/** Whether `numbers` only ever go one way, but for a rounding. */
const isOneWay = (numbers: number[]) => {
  const way = Math.sign((numbers.at(-1) ?? 0) - numbers[0])
  return numbers.every((each, at) => at === 0 || (each - numbers[at - 1]) * way >= -0.6)
}

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('the motion in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  const boxOf = async (at: string) => (await page.locator(at).boundingBox()) as Box
  /** Notes how far the corner of the sheet is from that of the card's face over it, in every frame that shows both. */
  const apart = () => page.evaluate(() => {
    const { document, requestAnimationFrame, window } = globalThis as unknown as { document: { querySelector: (at: string) => { getBoundingClientRect: () => Box } | null }; requestAnimationFrame: (run: () => void) => void; window: { gaps: number[] } }
    window.gaps = []
    const look = () => {
      const [sheet, face] = ['.w-sheet', '.w-ghost'].map((at) => document.querySelector(at)?.getBoundingClientRect())
      if (sheet && face) window.gaps.push(Math.max(Math.abs(sheet.x - face.x), Math.abs(sheet.y - face.y)))
      requestAnimationFrame(look)
    }
    look()
  })
  /** Notes the most that the words of the sheet and the face of its card show at once, in every frame. */
  const doubled = () => page.evaluate(() => {
    const { document, getComputedStyle, requestAnimationFrame, window } = globalThis as unknown as { document: { querySelector: (at: string) => object | null }; getComputedStyle: (part: object) => { opacity: string }; requestAnimationFrame: (run: () => void) => void; window: { both: number } }
    window.both = 0
    const look = () => {
      const [words, face] = ['.w-sheet .w-head .f-words', '.w-ghost .f-card'].map((at) => document.querySelector(at))
      if (words && face) window.both = Math.max(window.both, Math.min(Number(getComputedStyle(words).opacity), Number(getComputedStyle(face).opacity)))
      requestAnimationFrame(look)
    }
    look()
  })
  const gaps = () => page.evaluate(() => (globalThis as unknown as { gaps: number[] }).gaps)

  /** Notes the box of what is `at` the selector in every frame until `stop`. */
  const record = (at: string) => page.evaluate((selector) => {
    const { document, requestAnimationFrame, window } = globalThis as unknown as { document: { querySelector: (at: string) => { getBoundingClientRect: () => Box } | null }; requestAnimationFrame: (run: () => void) => void; window: { seen: Seen } }
    window.seen = { boxes: [], isOver: false }
    const look = () => {
      const box = document.querySelector(selector)?.getBoundingClientRect()
      if (box) window.seen.boxes.push({ x: box.x, y: box.y, width: box.width, height: box.height })
      if (!window.seen.isOver) requestAnimationFrame(look)
    }
    look()
  }, at)
  const stop = () => page.evaluate(() => {
    const { seen } = globalThis as unknown as { seen: Seen }
    seen.isOver = true
    return seen.boxes
  })

  beforeAll(async () => {
    const served = { a: spot('Alpha'), b: spot('Beta'), c: spot('Gamma'), d: spot('Delta'), e: spot('Epsilon') }
    site.worker = server({ members: {}, roles: { anyone: { members: [], can: Object.keys(served) } }, settings: {} } as never, served)
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    takes = 0
    await page?.close()
    page = await browser.newPage({ viewport: { width: 900, height: 700 }, reducedMotion: 'no-preference' })
    page.setDefaultTimeout(5000)
    await page.goto(site.origin)
    await page.locator('[data-card="e"]').waitFor()
    await pause(300)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('grows a sheet out of its card to the first row of the board, and back', async () => {
    const [card, first] = [await boxOf('[data-card="e"]'), await boxOf('[data-card="a"]')]
    await record('.w-sheet')
    await page.locator('[data-card="e"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(400)
    const opened = await stop()
    for (const side of ['x', 'y', 'width', 'height'] as const) expect([side, isOneWay(opened.map((box) => box[side]))]).toEqual([side, true])
    expect(opened[0].width).toBeLessThan((card.width + 439) / 2)
    expect([opened.at(-1)?.y, opened.at(-1)?.width]).toEqual([first.y, 439])
    await record('.w-sheet')
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    const closed = await stop()
    for (const side of ['x', 'y', 'width', 'height'] as const) expect([side, isOneWay(closed.map((box) => box[side]))]).toEqual([side, true])
    expect(await page.locator('.w-ghost').count()).toBe(0)
  })

  it.each(['a', 'c', 'e'])('keeps the sheet and the face of its card %s on one corner, and lands on the card', async (id) => {
    const card = await boxOf(`[data-card="${id}"]`)
    await apart()
    await doubled()
    await page.locator(`[data-card="${id}"] .w-face`).click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(400)
    await record('.w-sheet')
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    const all = await gaps()
    expect(all.length).toBeGreaterThan(4)
    expect(Math.max(...all)).toBeLessThan(1.5)
    expect(await page.evaluate(() => (globalThis as unknown as { both: number }).both)).toBeLessThan(0.1)
    const last = (await stop()).at(-1) as Box
    for (const side of ['x', 'y', 'width', 'height'] as const) expect(Math.abs(last[side] - card[side])).toBeLessThan(6)
  })

  it('opens a list that came late in one way, with what it holds at its own size', async () => {
    takes = 400
    await record('.w-sheet')
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(500)
    const seen = await stop()
    expect(isOneWay(seen.map(({ height }) => height))).toBe(true)
    expect((await boxOf('.w-sheet [data-key="row:0"]')).width).toBe(439 - 26)
  })

  it('slides a dropped card from where it was let go straight to its place', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    const from = await boxOf('[data-card="a"]')
    const middle = { x: from.x + from.width / 2, y: from.y + from.height / 2 }
    await page.mouse.move(middle.x, middle.y)
    await page.mouse.down()
    await page.mouse.move(middle.x + 60, middle.y + 60)
    await page.mouse.move(middle.x + 100, middle.y + 105)
    const held = await boxOf('[data-card="a"]')
    const slot = await boxOf('.w-slot')
    await record('[data-card="a"]')
    await page.mouse.up()
    await pause(600)
    const seen = await stop()
    const far = seen.map(({ x, y }) => Math.hypot(x - slot.x, y - slot.y))
    expect(Math.abs(far[0] - Math.hypot(held.x - slot.x, held.y - slot.y))).toBeLessThan(1)
    expect([isOneWay(far), Math.round(far.at(-1) ?? 9)]).toEqual([true, 0])
  })
})
