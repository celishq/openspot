import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { EMAIL } from '../../src/entities/entity.ts'
import { server } from '../../src/server.ts'
import type { Handlers, Served } from '../../src/spots/spot.ts'
import { SpotToml } from '../../src/spots/spot-toml.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'
import { seen, watch } from './watched.ts'

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

const TOMLS = {
  customers: 'title = "Customers"\n[on]\n"openspot.parts" = true\n[actions.delete]\ntitle = "Delete Account…"\ntakes = ["customer"]\noffers = ["actions"]\nclose = false\ndestructive = true\ninputs.customer = "text"\n',
  orders: 'title = "Orders"\n[on]\n"openspot.sheet.text" = true\n"openspot.sheet.more" = true\n[actions.mine]\ntakes = ["customer"]\noffers = ["facts"]\ninputs.customer = "text"\n[actions.refund]\nclose = false\ninputs.amount = "number"\ninputs.reason = "text"\n',
}

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('a page with sections of other spots in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let refunds: unknown[]
  let deleted: unknown[]
  let searched: unknown[]
  let answer: () => void
  let orders: number

  const handlers: Record<keyof typeof TOMLS, Handlers> = {
    customers: {
      show: ({ 'openspot.route': route }) => (route ? [{ frame: '', title: 'Alice', 'entity.customer': route }, { item: 'since', title: 'Since May', selectable: false }, { box: 'rest', from: 'customer' }] : [{ frame: '' }, { item: 'a', title: 'Alice', 'entity.customer': 'alice@example.com' }]),
      delete: ({ customer }) => void deleted.push(customer),
    },
    orders: {
      'openspot.sheet.text': ({ 'openspot.value': text }) => {
        searched.push(text)
        return [{ frame: '' }, ...(text === 'nothing' ? [] : [{ item: '1', title: 'Lamp' }])]
      },
      show: (input) => input['openspot.route'] ? [{ frame: '' }, { item: 'd', title: 'Detail of the lamp', selectable: 'false' }, { button: 'refund', title: 'Refund…', scope: 'spot', pin: 'bottom' }] : [{ frame: '' }, { item: '1', title: 'Lamp', icon: 'cube', 'entity.customer': 'alice@example.com' }, { button: 'refund', title: 'Refund…', scope: 'item' }],
      mine: async () => {
        await new Promise<void>((resolve) => { answer = resolve })
        if (!orders) return []
        return [{ frame: '' }, { item: '1', action: 'route push lamp', title: refunds.length ? 'Lamp, refunded' : 'Lamp' }, ...(orders > 1 ? [{ item: '2', title: 'Desk' }] : []), { button: 'refund', title: 'Refund…', scope: 'item' }]
      },
      refund: ({ amount, 'openspot.item': item }) => (amount === undefined ? [{ form: 'refund', title: 'Refund' }, { field: 'amount', title: 'Amount', type: 'number' }, { button: 'refund', title: 'Pay Back' }] : void refunds.push([item, amount])),
    },
  }

  /** Where the words of each part of the open sheet start. */
  const startsOf = (parts: string) => page.locator(`.w-sheet :is(${parts})`).evaluateAll((all) => all.map((part) => {
    const { document } = globalThis as unknown as { document: { createRange: () => { selectNodeContents: (of: unknown) => void; getBoundingClientRect: () => { x: number } } } }
    const words = document.createRange()
    words.selectNodeContents(part)
    return [(part as unknown as { textContent: string }).textContent, Math.round(words.getBoundingClientRect().x)]
  }))

  beforeAll(async () => {
    const served = Object.fromEntries(Object.entries(TOMLS).map(([name, toml]): [string, Served] => {
      const { title = name, actions } = new SpotToml(toml)
      return [name, { handlers: handlers[name as keyof typeof TOMLS], inputs: Object.fromEntries(Object.entries(actions).map(([action, { inputs }]) => [action, inputs])), settings: {}, bindings: {}, toml, title }]
    }))
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['customers', 'orders'] } }, settings: {}, entities: { customer: { key: EMAIL, isLoose: true, open: 'customers' } } }, served })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    refunds = []
    deleted = []
    searched = []
    answer = () => undefined
    orders = 1
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('shows before its slow part has come, and refunds an order there', async () => {
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Since May').waitFor()
    expect(await page.getByText('Loading…').isVisible()).toBe(true)
    await expect.poll(async () => { answer(); return page.getByText('Lamp').isVisible() }).toBe(true)
    await rested(page)
    await page.getByText('Lamp').click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Refund…' }).click()
    await page.getByLabel('Amount').fill('5')
    await page.getByRole('button', { name: 'Pay Back' }).click()
    await expect.poll(async () => { answer(); return page.getByText('Lamp, refunded').isVisible() }).toBe(true)
    expect(refunds).toEqual([['1', 5]])
  })

  it('keeps every word of its page as it comes back from a sheet, with no word of loading', async () => {
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Loading…').waitFor()
    await expect.poll(async () => { answer(); return page.getByText('Lamp').isVisible() }).toBe(true)
    await page.getByText('Lamp').click()
    await page.getByText('Detail of the lamp').waitFor()
    await rested(page)
    await page.keyboard.press('Escape')
    await page.getByText('Since May').waitFor()
    await rested(page)
    await watch(page, '.w-sheet .w-body')
    await pause(700)
    answer()
    await pause(300)
    expect(await seen(page)).toEqual(['Since MayOrders Lamp'])
  })

  it('has two states for a part with nothing, of one height, and one when it opens again', async () => {
    orders = 0
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Loading…').waitFor()
    await rested(page)
    const height = async () => (await page.locator('.w-sheet').boundingBox())?.height
    const first = await height()
    await watch(page, '.w-sheet .w-body')
    await expect.poll(async () => { answer(); return page.getByText('Nothing here').isVisible() }).toBe(true)
    expect([await seen(page), await height()]).toEqual([['Since MayOrders Loading…', 'Since MayOrders Nothing here'], first])
    await page.keyboard.press('Escape')
    await page.getByText('Since May').waitFor({ state: 'detached' })
    await rested(page)
    await page.getByText('Alice').click()
    await page.getByText('Since May').waitFor()
    await rested(page)
    await watch(page, '.w-sheet .w-body')
    await pause(400)
    answer()
    await pause(300)
    expect(await seen(page)).toEqual(['Since MayOrders Nothing here'])
  })

  it('takes its new height at once when more comes', async () => {
    orders = 2
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Loading…').waitFor()
    await rested(page)
    const height = async () => (await page.locator('.w-sheet').boundingBox())?.height ?? 0
    const low = await height()
    const moves = page.evaluate(async () => {
      const { document, requestAnimationFrame } = globalThis as unknown as { document: { getAnimations: () => { effect: { target: { closest: (at: string) => object | null } } }[] }; requestAnimationFrame: (run: () => void) => void }
      let count = 0
      for (let frames = 0; frames < 90; frames++) {
        await new Promise<void>((resolve) => requestAnimationFrame(() => resolve()))
        count += document.getAnimations().filter(({ effect }) => effect.target.closest('.w-glass')).length
      }
      return count
    })
    answer()
    await page.getByText('Desk').waitFor()
    expect([await moves, await height() > low]).toEqual([0, true])
  })

  it('has its actions as buttons at its foot, starts its lines on one edge, and leaves Return to its rows', async () => {
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Loading…').waitFor()
    await rested(page)
    const starts = await startsOf('.f-row .f-title')
    await page.keyboard.press('Enter')
    expect(starts).toEqual(starts.map(([words]) => [words, starts[0][1]]))
    await expect.poll(async () => { answer(); return page.getByText('Lamp').isVisible() }).toBe(true)
    await page.keyboard.press('Enter')
    await page.getByText('Detail of the lamp').waitFor()
    await page.keyboard.press('Escape')
    await rested(page)
    expect(deleted).toEqual([])
    const [foot, row] = await Promise.all(['.w-foot-buttons .w-button', '.w-sheet .w-row'].map((part) => page.locator(part).first().boundingBox()))
    expect(foot?.x).toBe(row?.x)
    await page.locator('.w-foot-buttons').getByRole('button', { name: 'Delete Account…' }).click()
    await expect.poll(() => deleted).toEqual(['alice@example.com'])
  })

  it('starts what a search says, the labels of a form and the title of a row with an icon on the lines of its header and its search', async () => {
    await page.goto(`${site.origin}/#/orders`)
    await page.locator('.w-row').first().waitFor()
    await rested(page)
    const [[, title], [, row]] = await startsOf('h1, .w-row .f-title')
    expect(row).toBe(title)
    const text = await page.locator('.w-search').evaluate((field) => Math.round((field as unknown as { getBoundingClientRect: () => { x: number } }).getBoundingClientRect().x) + 13)
    await page.locator('.w-search').fill('nothing')
    await page.getByText('No results').waitFor()
    expect(await startsOf('.w-empty')).toEqual([['No results', text]])
    await page.locator('.w-search').fill('')
    await page.getByText('Lamp').click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Refund…' }).click()
    await page.getByLabel('Amount').waitFor()
    await rested(page)
    expect(await startsOf('.w-label')).toEqual([['Amount', text]])
  })

  it('leaves the button of a page with nothing else to select alone until an arrow goes to it', async () => {
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await expect.poll(async () => { answer?.(); return page.getByText('Lamp').isVisible() }).toBe(true)
    await page.getByText('Lamp').click()
    await page.getByText('Detail of the lamp').waitFor()
    await rested(page)
    const refund = page.locator('.w-foot-buttons').getByRole('button', { name: 'Refund…' })
    const isOn = () => refund.evaluate((button) => button.matches(':focus'))
    expect(await isOn()).toBe(false)
    await page.keyboard.press('ArrowDown')
    expect(await isOn()).toBe(true)
  })

  it('reaches the heading of a section by an arrow, and Return there opens its spot', async () => {
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await expect.poll(async () => { answer(); return page.getByText('Lamp').isVisible() }).toBe(true)
    await rested(page)
    await expect.poll(() => page.locator('.w-row .w-press:focus').count()).toBe(1)
    await page.keyboard.press('ArrowUp')
    const heading = page.locator('.f-heading').getByRole('button', { name: 'Orders' })
    expect(await heading.evaluate((button) => button.matches(':focus'))).toBe(true)
    await page.keyboard.press('Enter')
    await page.getByRole('heading', { level: 1, name: 'Orders' }).waitFor()
    await rested(page)
    expect(await page.locator('.w-search').inputValue()).toBe('alice@example.com')
    expect(searched).toEqual(['alice@example.com'])
    await page.keyboard.press('Escape')
    await page.getByText('Since May').waitFor()
  })

  it('has buttons at its foot as high as the search', async () => {
    await page.goto(`${site.origin}/#/orders`)
    await page.locator('.w-row').first().waitFor()
    const { height } = await page.locator('.w-search').boundingBox() ?? {}
    await page.goto('about:blank')
    await page.goto(`${site.origin}/#/customers`)
    await page.getByText('Alice').click()
    await page.getByText('Loading…').waitFor()
    await rested(page)
    expect((await page.locator('.w-foot-buttons .w-button').boundingBox())?.height).toBeCloseTo(height ?? 0, 3)
  })

  it('opens from a row of another spot, and Escape goes back to it', async () => {
    await page.goto(`${site.origin}/#/orders`)
    await page.getByText('Lamp').click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Open Customer' }).click()
    await page.getByText('Since May').waitFor()
    answer()
    await rested(page)
    await page.keyboard.press('Escape')
    await page.getByText('Since May').waitFor({ state: 'detached' })
    expect(await page.getByText('Lamp').isVisible()).toBe(true)
  })
})
