import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { EMAIL } from '../../src/entities/entity.ts'
import { server } from '../../src/server.ts'
import type { Handlers, Served } from '../../src/spots/spot.ts'
import { SpotToml } from '../../src/spots/spot-toml.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

const TOMLS = {
  accounts: 'title = "Accounts"\n[actions.account]\ntakes = ["customer"]\noffers = ["facts"]\ninputs.customer = "text"\n',
  orders: 'title = "Orders"\n[actions.mine]\ntakes = ["customer"]\noffers = ["facts"]\ninputs.customer = "text"\n[actions.refund]\nclose = false\ninputs.amount = "number"\n',
}

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('the page of an entity in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let refunds: unknown[]
  let answer: () => void

  const handlers: Record<keyof typeof TOMLS, Handlers> = {
    accounts: {
      show: () => [{ frame: '' }, { item: 'a', title: 'Alice', 'entity.customer': 'alice@example.com' }],
      account: () => [{ frame: '', name: 'Alice' }, { item: 'since', title: 'Since May' }],
    },
    orders: {
      show: () => [{ frame: '' }, { item: '1', title: 'Lamp', 'entity.customer': 'alice@example.com' }],
      mine: async () => {
        await new Promise<void>((resolve) => { answer = resolve })
        return [{ item: '1', title: refunds.length ? 'Lamp, refunded' : 'Lamp' }, { button: 'refund', title: 'Refund…', scope: 'item' }]
      },
      refund: ({ amount, 'openspot.item': item }) => (amount === undefined ? [{ form: 'refund', title: 'Refund' }, { field: 'amount', title: 'Amount', type: 'number' }, { button: 'refund', title: 'Pay Back' }] : void refunds.push([item, amount])),
    },
  }

  beforeAll(async () => {
    const served = Object.fromEntries(Object.entries(TOMLS).map(([name, toml]): [string, Served] => {
      const { title = name, actions } = new SpotToml(toml)
      return [name, { handlers: handlers[name as keyof typeof TOMLS], inputs: Object.fromEntries(Object.entries(actions).map(([action, { inputs }]) => [action, inputs])), settings: {}, bindings: {}, toml, title }]
    }))
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['accounts', 'orders'] } }, settings: {}, entities: { customer: { title: 'Customers', key: EMAIL, isLoose: true, list: 'accounts' } } }, served })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    refunds = []
    answer = () => undefined
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('shows before its slow part has come, and refunds an order there', async () => {
    await page.goto(`${site.origin}/#/customer`)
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
