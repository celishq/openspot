import { mkdirSync } from 'node:fs'
import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers } from '../../src/spots/spot.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

const PAGE = 50
const TOML = 'title = "Orders"\n[on]\n"openspot.sheet.text" = true\n"openspot.sheet.more" = true\n[actions.press]\ntitle = "Look"\nclose = false\n[actions.status]\nclose = false\n'
const BUYERS = ['Alice Moore', 'Omar Haddad', 'Maria Santos', 'Lea Fischer', 'Bartholomew Featherstonehaugh', 'Noah Okafor']
const STATES = ['Paid', 'Paid', 'Refunded', 'Waiting', 'Failed']
const ORDERS = Array.from({ length: 200 }, (_, at) => ({ id: 1200 - at, customer: BUYERS[at % 6], status: STATES[at % 5], total: ((at * 7919) % 24000) / 100 + 4, country: ['Germany', 'Japan', 'Brazil'][at % 3] }))

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('a list with columns in %s', (name, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let asked: string[]
  let fails: boolean
  let root: Record<string, unknown> | undefined
  let hold: Promise<void> | undefined
  let status: string | undefined

  const list = async (word: string, input: Record<string, unknown>) => {
    const [text, sort, after] = ['value', 'sort', 'after'].map((key) => String(input[`openspot.${key}`] ?? ''))
    asked.push([word, text, sort, after].filter(Boolean).join(' '))
    await hold
    if (fails) throw new Error('The database is away.')
    const isDown = sort.startsWith('-')
    const key = (isDown ? sort.slice(1) : sort) as 'id' | 'customer' | 'status' | 'total' | 'country' | ''
    const found = ORDERS.filter((order) => order.customer.toLowerCase().includes(text.toLowerCase()) && (!status || status === 'all' || order.status === status))
    if (key) found.sort((a, b) => (a[key] < b[key] ? -1 : a[key] > b[key] ? 1 : 0) * (isDown ? -1 : 1))
    const from = after ? found.findIndex(({ id }) => String(id) === after) + 1 : 0
    return [
      ...(root && word === 'show' ? [{ frame: '', ...root }] : []),
      ...(status && word === 'show' ? [{ field: 'status', type: 'choice', value: status }, ...['all', ...new Set(STATES)].map((option) => ({ option, parent: 'status', title: option }))] : []),
      { box: 'orders', role: 'list', ...(root?.width === 'wide' ? { select: 'all' } : {}), 'column.id': 'Order', 'column.customer': 'Customer', 'column.status': 'Status', 'column.total': 'Total', 'column.country': 'Country', numbers: ['total'], sort },
      ...found.slice(from, from + PAGE).map((order) => ({ item: `${order.id}`, parent: 'orders', title: `#${order.id} · ${order.customer}`, detail: order.status, 'data.id': `#${order.id}`, 'data.customer': order.customer, 'data.status': order.status, 'data.total': `$${order.total.toFixed(2)}`, 'data.country': order.country })),
    ]
  }
  const handlers: Handlers = {
    show: (input) => list('show', input),
    'openspot.sheet.text': (input) => list('text', input),
    'openspot.sheet.more': (input) => list('more', input),
    press: () => undefined,
    status: ({ 'openspot.value': value }) => {
      status = String(value)
    },
  }

  const row = (at: number) => page.locator('.w-body .w-row').nth(at)
  const title = (called: string) => page.getByRole('button', { name: `Sort by ${called}` })
  const open = async (width: number) => {
    await page.setViewportSize({ width, height: 700 })
    await page.goto(`${site.origin}/#/orders`)
    await row(0).waitFor()
    await rested(page)
  }
  const picture = async (called: string) => {
    if (!process.env.PICTURES) return
    mkdirSync('.temp/table', { recursive: true })
    await rested(page)
    await page.screenshot({ path: `.temp/table/${name}-${called}.png` })
  }

  beforeAll(async () => {
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['orders'] } }, settings: {} }, served: { orders: { handlers, inputs: { press: {}, status: {} }, settings: {}, bindings: {}, databases: {}, toml: TOML, title: 'Orders' } } })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    ;[asked, fails, hold, root, status] = [[], false, undefined, undefined, undefined]
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('starts on its first row, and a menu over it filters it', async () => {
    status = 'all'
    await open(1000)
    await expect.poll(() => row(0).evaluate((each) => each.matches(':focus-within'))).toBe(true)
    await page.locator('select').selectOption('Failed')
    await expect.poll(() => page.locator('.w-body .w-row').count()).toBe(40)
    expect(await row(0).innerText()).toContain('Failed')
    expect(await page.locator('select').inputValue()).toBe('Failed')
  })

  it('marks a menu that an arrow reaches, and opens it on Return', async () => {
    status = 'all'
    await open(1000)
    expect(await page.locator('.w-hints').innerText()).not.toMatch(/Choose/)
    await page.evaluate(() => {
      const { HTMLSelectElement } = globalThis as unknown as { HTMLSelectElement: { prototype: { showPicker: () => void } } }
      HTMLSelectElement.prototype.showPicker = () => Object.assign(globalThis, { opened: true })
    })
    await page.keyboard.press('ArrowUp')
    await page.keyboard.press('ArrowUp')
    const menu = page.locator('select')
    if (!(await menu.evaluate((part) => part.matches(':focus')))) await page.keyboard.press('ArrowDown')
    expect(await menu.evaluate((part) => [part.matches(':focus'), (globalThis as unknown as { getComputedStyle: (of: unknown) => { outlineStyle: string } }).getComputedStyle(part).outlineStyle])).toEqual([true, 'solid'])
    expect(await page.locator('.w-hints').innerText()).toMatch(/Choose/)
    await page.keyboard.press('Enter')
    expect(await page.evaluate(() => (globalThis as unknown as { opened?: boolean }).opened)).toBe(true)
  })

  it('is a table in a wide window, and a plain list in a narrow one', async () => {
    await open(1000)
    const sheet = () => page.locator('.w-sheet').evaluate((part) => (part as unknown as { offsetWidth: number }).offsetWidth)
    expect([await sheet(), await page.locator('.w-titles > *').allTextContents(), await row(0).textContent()]).toEqual([889, ['Order', 'Customer', 'Status', 'Total', 'Country'], '#1200Alice MoorePaid$4.00Germany'])
    await picture('wide')
    await page.setViewportSize({ width: 560, height: 700 })
    await expect.poll(sheet).toBe(528)
    await picture('middle')
    await page.setViewportSize({ width: 390, height: 700 })
    await page.locator('.w-titles').waitFor({ state: 'detached' })
    expect(await row(0).textContent()).toBe('#1200 · Alice MoorePaid$4.00')
    await picture('phone')
  })

  it('is as wide as its frame asks, in cells or the whole window, also while it is searched', async () => {
    const sheet = () => page.locator('.w-sheet').evaluate((part) => (part as unknown as { offsetWidth: number }).offsetWidth)
    root = { width: 'full' }
    await open(1300)
    expect(await sheet()).toBe(1268)
    await page.locator('.w-sheet').getByRole('searchbox').fill('alice')
    await expect.poll(() => asked.at(-1)).toBe('text alice')
    await rested(page)
    expect(await sheet()).toBe(1268)
    await page.setViewportSize({ width: 390, height: 700 })
    await expect.poll(sheet).toBe(358)
    root = { width: 8 }
    await page.reload()
    await open(1300)
    expect(await sheet()).toBe(589)
  })

  it('names what its author mistyped in the console, once, and shows the list', async () => {
    const said: string[] = []
    page.on('console', (line) => void (line.type() === 'warning' && said.push(line.text())))
    root = { width: 'wide' }
    await open(1000)
    await title('Total').click()
    await title('Total, descending').waitFor()
    expect(said).toEqual(['orders.spot: select takes many, and got all.', 'orders.spot: width takes 4 to 16 or full, and got wide.'])
  })

  it('lines each cell up with its title, and keeps the titles in place over the rows', async () => {
    await open(1000)
    await page.locator('.w-sheet .w-body').evaluate((part) => (part as unknown as { scrollTo: (x: number, y: number) => void }).scrollTo(0, 333))
    await picture('scrolled')
    const boxes = async (of: string) => page.locator(of).evaluateAll((parts) => parts.map((part) => { const { x, width } = (part as unknown as { getBoundingClientRect: () => { x: number; width: number } }).getBoundingClientRect(); return [Math.round(x), Math.round(width)] }))
    expect(await boxes('.w-titles > *')).toEqual(await boxes('.w-row:nth-child(12) .w-cell'))
    const [body, titles] = [await page.locator('.w-body').boundingBox(), await page.locator('.w-titles').boundingBox()]
    expect([titles!.y - body!.y, titles!.width]).toEqual([0, body!.width - 17])
    const ends = await Promise.all(['.w-sheet', '.w-body', '.w-titles'].map((part) => page.locator(part).evaluate((each) => (each as unknown as { getBoundingClientRect: () => { right: number } }).getBoundingClientRect().right)))
    expect(ends.map((end) => ends[0] - end)).toEqual([0, 0, 13])
  })

  it('sorts by a title, the other way the next time, and loads more and searches in that order', async () => {
    await open(1000)
    await title('Total').click()
    await title('Total, descending').waitFor()
    const largest = Math.max(...ORDERS.map(({ total }) => total)).toFixed(2)
    expect(await row(0).textContent()).toContain(`$${largest}`)
    await picture('sorted')
    await page.locator('.w-sheet .w-body').evaluate((part) => (part as unknown as { scrollTo: (x: number, y: number) => void }).scrollTo(0, 1e6))
    await expect.poll(() => page.locator('.w-body .w-row').count()).toBe(100)
    expect(asked.at(-1)).toMatch(/^more -total \d+$/)
    await page.locator('.w-sheet').getByRole('searchbox').fill('alice')
    await expect.poll(() => asked.at(-1)).toBe('text alice -total')
    await title('Total').click()
    await title('Total, ascending').waitFor()
    expect([asked.at(-1), await row(0).textContent()]).toEqual(['text alice total', expect.stringContaining('$4.00')])
    await title('Customer').click()
    await title('Customer, ascending').waitFor()
    expect(asked.at(-1)).toBe('text alice customer')
  })

  it('keeps its rows and their order when a sort fails, and says why', async () => {
    await open(1000)
    await title('Customer').click()
    await title('Customer, ascending').waitFor()
    let release = () => {}
    hold = new Promise((resolve) => { release = resolve })
    await title('Total').click()
    await page.locator('.w-asked').waitFor()
    expect(await row(0).textContent()).toContain('Alice Moore')
    fails = true
    release()
    await page.getByText('The database is away.').waitFor()
    await title('Customer, ascending').waitFor()
    expect([await row(0).textContent(), await page.locator('.w-asked').count()]).toEqual([expect.stringContaining('Alice Moore'), 0])
    fails = false
    await page.locator('.w-sheet').getByRole('searchbox').fill('omar')
    await expect.poll(() => asked.at(-1)).toBe('text omar customer')
  })

  it('turns a sort round at a second press, also before the spot has answered', async () => {
    await open(1000)
    let release = () => {}
    hold = new Promise((resolve) => { release = resolve })
    await title('Total').click()
    await title('Total').click()
    release()
    await title('Total, ascending').waitFor()
    expect(asked.slice(-2)).toEqual(['show -total', 'show total'])
  })

  it('sorts from the menu, also where it has no titles', async () => {
    await open(390)
    await row(0).click({ button: 'right' })
    await picture('menu')
    expect(await page.getByRole('menuitem').first().innerText()).toMatch(/^Sort by/)
    await page.getByRole('menuitem', { name: 'Sort by Total' }).click()
    await expect.poll(() => asked.at(-1)).toBe('show -total')
    await expect.poll(() => row(0).textContent()).toContain('$2')
  })

  it('opens on its first row, and not on a title', async () => {
    await open(1000)
    expect(await page.evaluate(() => (globalThis as unknown as { document: { activeElement: { dataset: { press: string } } } }).document.activeElement.dataset.press)).toBe('1200')
  })
})
