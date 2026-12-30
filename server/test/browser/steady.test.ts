import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers, Served } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))
const spot = (title: string, handlers: Handlers, inputs: Served['inputs'] = {}): Served => ({ handlers, inputs, settings: {}, bindings: {}, toml: `title = "${title}"\n[actions.add]\nclose = false\n`, title })

/** Every text that the page showed at `at` since it was watched, each once in a row. */
const watch = (page: Page, at: string) => page.evaluate((selector) => {
  const { document, MutationObserver } = globalThis as unknown as { document: { querySelector: (at: string) => { textContent: string } | null; body: object }; MutationObserver: new (hear: () => void) => { observe: (at: object, of: object) => void } }
  const seen: string[] = []
  const look = () => {
    const now = document.querySelector(selector)?.textContent.replace(/\s+/g, ' ').trim() ?? ''
    if (seen.at(-1) !== now) seen.push(now)
  }
  look()
  new MutationObserver(look).observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true })
  Object.assign(globalThis, { seen })
}, at)
const seen = (page: Page) => page.evaluate(() => (globalThis as unknown as { seen: string[] }).seen)

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('a page that waits in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let count: number
  let takes: number
  let carries: boolean
  const served = {
    a: spot('Alpha', {
      show: async ({ 'openspot.route': route }) => {
        const now = count
        await pause(takes)
        return `frame=\ndetail=${now} kept\n${carries && !route ? 'sheet=frame=one\\n\\nitem=one\\ntitle=Carried\\n\\nitem=add\\ntitle=Add\\naction=add\n' : ''}\nitem=one\ntitle=${route ? `Inside ${now}` : `Count ${now}`}\naction=${route ? 'add' : 'route push one'}\n\nitem=add\ntitle=Add\naction=add\n`
      },
      add: async () => {
        await pause(takes)
        count++
      },
    }, { add: {} }),
  }

  beforeAll(async () => {
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['a'] } }, settings: {} } as never, served })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    ;[count, takes, carries] = [1, 0, false]
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
    await page.goto(site.origin)
    await page.locator('[data-card="a"]').getByText('1 kept').waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('opens a spot whose answer is quick with that answer on it, and no word of loading', async () => {
    await watch(page, '.w-sheet .w-body')
    await page.locator('.w-face').click()
    await page.getByText('Count 1').waitFor()
    expect(await seen(page)).toEqual(['', 'Count 1Add'])
  })

  it('opens a spot that takes long at once with a word of loading, and leaves it when the person closes it first', async () => {
    takes = 600
    await page.locator('.w-face').click()
    await page.getByText('Loading…').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await pause(700)
    expect(await page.locator('.w-sheet').count()).toBe(0)
  })

  it('opens it again on what it last showed, then on what is new', async () => {
    await page.locator('.w-face').click()
    await page.getByText('Count 1').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    ;[count, takes] = [5, 400]
    await watch(page, '.w-sheet .w-body')
    await page.locator('.w-face').click()
    await page.getByText('Count 5').waitFor()
    expect(await seen(page)).toEqual(['', 'Count 1Add', 'Count 5Add'])
  })

  it('forgets what it kept once an action is done, and the card says what is new before the sheet leaves it', async () => {
    await page.locator('.w-face').click()
    await page.getByText('Count 1').click()
    await page.getByText('Inside 1').waitFor()
    await page.getByRole('button', { name: 'Back' }).click()
    await page.getByRole('button', { name: 'Add', exact: true }).click()
    await page.getByText('Count 2').waitFor()
    await page.locator('[data-card="a"]').getByText('2 kept').waitFor({ state: 'attached' })
    await watch(page, '.w-sheet .w-body')
    await page.getByText('Count 2').click()
    await page.getByText('Inside 2').waitFor()
    expect((await seen(page)).join()).not.toContain('Inside 1')
  })

  it('opens a sheet that an answer carried at once, then on what is new', async () => {
    carries = true
    await page.locator('.w-face').click()
    await page.getByText('Count 1').waitFor()
    takes = 400
    await watch(page, '.w-sheet .w-body')
    await page.getByText('Count 1').click()
    await page.getByText('Inside 1').waitFor()
    expect((await seen(page)).slice(1)).toEqual(['CarriedAdd', 'Inside 1Add'])
  })

  it('says that it works only when that takes long', async () => {
    takes = 900
    const opacity = () => page.locator('.w-busy').evaluate((busy) => Number((globalThis as unknown as { getComputedStyle: (of: unknown) => { opacity: string } }).getComputedStyle(busy).opacity))
    await page.locator('.w-face').click()
    await page.getByText('Count 1').waitFor()
    await page.getByRole('button', { name: 'Add', exact: true }).click()
    expect(await opacity()).toBe(0)
    await expect.poll(opacity).toBeGreaterThan(0)
    await page.getByText('Count 2').waitFor()
  })

  it('holds a quiet card until its first answer', async () => {
    takes = 500
    await page.reload()
    await page.locator('.w-quiet').waitFor()
    await page.locator('[data-card="a"]').getByText('1 kept').waitFor()
    expect(await page.locator('.w-quiet').count()).toBe(0)
  })
})
