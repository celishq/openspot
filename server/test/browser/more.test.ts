import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

const PAGE = 50
const TOML = 'title = "Orders"\n[on]\n"openspot.sheet.text" = true\n"openspot.sheet.more" = true\n[actions.pay]\nclose = false\n'

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('a long list in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let count: number
  let asked: string[]
  let fails: boolean
  let pinned: { item: string; title: string; pin: string }[]
  let hold: Promise<void> | undefined

  const orders = (after: number, text = '') => Array.from({ length: count }, (_, at) => count - at)
    .filter((order) => order < after && `buyer${order % 100}@example.com`.includes(text)).slice(0, PAGE)
    .map((order) => ({ item: `${order}`, title: `Order ${order}`, action: 'pay' }))
  const handlers: Handlers = {
    show: () => [{ frame: '', title: 'Orders' }, ...orders(Number.POSITIVE_INFINITY), ...pinned],
    'openspot.sheet.text': ({ 'openspot.value': text }) => {
      asked.push(`text ${text}`)
      if (fails) throw new Error('The database is away.')
      return orders(Number.POSITIVE_INFINITY, String(text))
    },
    'openspot.sheet.more': async ({ 'openspot.after': after, 'openspot.value': text }) => {
      asked.push(`more ${after}${text ? ` ${text}` : ''}`)
      await hold
      if (fails) throw new Error('The database is away.')
      return orders(Number(after), text ? String(text) : '')
    },
    pay: () => undefined,
  }

  const rows = () => page.locator('.w-body .w-row').count()
  const body = () => page.locator('.w-sheet .w-body')
  const scroll = (to: number) => body().evaluate((part, top) => (part as unknown as { scrollTo: (x: number, y: number) => void }).scrollTo(0, top), to)
  const top = () => body().evaluate((part) => (part as unknown as { scrollTop: number }).scrollTop)
  const search = () => page.locator('.w-sheet').getByRole('searchbox')
  const until = (wanted: number) => expect.poll(rows, { timeout: 5000 }).toBe(wanted)

  beforeAll(async () => {
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['orders'] } }, settings: {} }, served: { orders: { handlers, inputs: { pay: {} }, settings: {}, bindings: {}, databases: {}, toml: TOML, title: 'Orders' } } })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    ;[count, asked, fails, pinned, hold] = [10_000, [], false, [], undefined]
    await page?.close()
    page = await browser.newPage({ viewport: { width: 1000, height: 700 } })
    page.setDefaultTimeout(5000)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })
  const open = async () => {
    await page.goto(`${site.origin}/#/orders`)
    await page.getByText(`Order ${count}`, { exact: true }).waitFor()
  }

  it('asks for the next rows near its end, once, and keeps the place of the person', async () => {
    await open()
    expect(asked).toEqual([])
    let release = () => {}
    hold = new Promise((resolve) => { release = resolve })
    await scroll(1e6)
    await page.getByText('Loading…').waitFor()
    await scroll(1e6)
    const at = await top()
    release()
    await until(100)
    expect([asked, await top(), await page.getByText('Loading…').count()]).toEqual([['more 9951'], at, 0])
  })

  it('loads to the end, then asks no more', async () => {
    count = 120
    await open()
    for (const wanted of [100, 120]) {
      await scroll(1e6)
      await until(wanted)
    }
    await scroll(1e6)
    await expect.poll(() => asked).toEqual(['more 71', 'more 21', 'more 1'])
    await scroll(0)
    await scroll(1e6)
    await page.waitForTimeout(100)
    expect(asked.length).toBe(3)
  })

  it('fills a sheet that its first rows leave room in', async () => {
    count = 3
    await open()
    await expect.poll(() => asked).toEqual(['more 1'])
  })

  it('searches every row, shows what the spot found though no row says it, and loads more of that', async () => {
    await open()
    await scroll(400)
    await search().pressSequentially('buyer7@')
    await page.getByText('Order 9907', { exact: true }).waitFor()
    await page.getByText('Order 10000', { exact: true }).waitFor({ state: 'detached' })
    expect([asked, await rows(), await top()]).toEqual([['text buyer7@'], 50, 0])
    await scroll(1e6)
    await until(100)
    expect(asked[1]).toBe('more 5007 buyer7@')
    await search().fill('nobody')
    await page.getByText('No results').waitFor()
    await search().fill('')
    await page.getByText('Order 10000', { exact: true }).waitFor()
    expect(await rows()).toBe(50)
  })

  it('drops the next rows of a list that a search left behind', async () => {
    await open()
    let release = () => {}
    hold = new Promise((resolve) => { release = resolve })
    await scroll(1e6)
    await expect.poll(() => asked).toEqual(['more 9951'])
    await search().fill('buyer7@')
    await page.getByText('Order 9907', { exact: true }).waitFor()
    release()
    await page.waitForTimeout(100)
    expect([await rows(), asked]).toEqual([50, ['more 9951', 'text buyer7@']])
  })

  it('asks for the rows after the last one that scrolls, and keeps a pinned one under them', async () => {
    pinned = [{ item: 'add', title: 'Add an order', pin: 'bottom' }]
    await open()
    await scroll(1e6)
    await until(101)
    expect([asked, await page.locator('.w-body .w-row').last().textContent()]).toEqual([['more 9951'], expect.stringContaining('Add an order')])
  })

  it('says why a search failed in place of the old rows, and tries again', async () => {
    await open()
    fails = true
    await search().fill('buyer7@')
    await page.getByText('The database is away.').waitFor()
    expect(await rows()).toBe(0)
    fails = false
    await page.getByRole('button', { name: 'Try again' }).click()
    await page.getByText('Order 9907', { exact: true }).waitFor()
    expect([asked, await search().inputValue()]).toEqual([['text buyer7@', 'text buyer7@'], 'buyer7@'])
  })

  it('says why the next rows did not come, and tries again', async () => {
    await open()
    fails = true
    await scroll(1e6)
    await page.getByText('The database is away.').waitFor()
    fails = false
    await page.getByRole('button', { name: 'Try again' }).click()
    await until(100)
    expect(asked).toEqual(['more 9951', 'more 9951'])
  })

  it('keeps the rows it loaded when an action changes the list', async () => {
    await open()
    await scroll(1e6)
    await until(100)
    await page.getByRole('button', { name: 'Order 9920', exact: true }).scrollIntoViewIfNeeded()
    const at = await top()
    count = 10_001
    await page.getByRole('button', { name: 'Order 9920', exact: true }).click()
    await page.getByText('Order 10001', { exact: true }).waitFor()
    expect([await rows(), Math.abs((await top()) - at) < 60]).toEqual([100, true])
  })
})
