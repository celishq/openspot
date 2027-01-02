import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Served } from '../../src/spots/spot.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

/** As many spots as a browser asks at once over plain HTTP. */
const IDS = Array.from({ length: 6 }, (_, at) => `spot-${at}`)

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('the work of the page in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let gate: Promise<void>
  let open: () => void
  let asked: number

  /** How many times the page was built since the last call. */
  const built = () => page.evaluate(() => {
    const window = globalThis as unknown as { built: number }
    const { built } = window
    window.built = 0
    return built
  })
  const shut = () => {
    gate = new Promise((resolve) => { open = resolve })
  }
  const waiting = (count: number) => expect.poll(() => asked).toBe(count)

  beforeAll(async () => {
    const spot = (id: string): Served => ({
      handlers: { show: async () => {
        asked++
        await gate
        return `frame=\ndetail=Card of ${id}\n\nitem=one\ntitle=One\n`
      } },
      inputs: {}, settings: {}, bindings: {}, toml: `title = "${id}"\n`, title: id,
    })
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: IDS } }, settings: {} } as never, served: Object.fromEntries(IDS.map((id) => [id, spot(id)])) })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    asked = 0
    shut()
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
    await page.addInitScript(() => {
      const { Element, window } = globalThis as unknown as { Element: { prototype: object }; window: { built: number } }
      const own = Object.getOwnPropertyDescriptor(Element.prototype, 'innerHTML') as PropertyDescriptor
      window.built = 0
      Object.defineProperty(Element.prototype, 'innerHTML', { ...own, set(text: string) {
        window.built++
        own.set?.call(this, text)
      } })
    })
    await page.goto(site.origin)
    await waiting(IDS.length)
    await built()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('draws the answers of many spots that come together in fewer drawings than spots', async () => {
    open()
    await page.waitForFunction((count) => (globalThis as unknown as { document: { querySelectorAll: (at: string) => { textContent: string }[] } }).document.querySelectorAll('.w-card:not(.w-quiet, [data-card^="openspot."])').length === count, IDS.length)
    expect(await built()).toBeLessThanOrEqual(IDS.length / 2)
  })

  it('draws nothing for an answer that says what already shows', async () => {
    open()
    await page.getByText('Card of spot-5').waitFor()
    await page.locator('[data-open="spot-0"]').click()
    await page.locator('.w-sheet').getByText('One').waitFor()
    shut()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await waiting(IDS.length + 2)
    await rested(page)
    await built()
    const answer = page.waitForResponse((response) => response.request().method() === 'POST')
    open()
    await answer
    await page.waitForTimeout(200)
    expect(await built()).toBe(0)
  })
})
