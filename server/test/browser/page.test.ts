import { mkdirSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { type Browser, chromium, type Locator, type Page } from 'playwright'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { rested } from './rested.ts'
import { Shop } from './shop.ts'

const pictures = fileURLToPath(new URL('../../.temp/', import.meta.url))

describe('a teammate with no Mac', () => {
  const shop = new Shop()
  let browser: Browser
  let page: Page
  let line: string
  const faults: string[] = []

  const picture = (name: string) => page.screenshot({ path: `${pictures}${name}.png` })
  const refund = async (order: string, amount: string) => {
    await page.getByRole('button', { name: 'Refund an order' }).click()
    await page.getByLabel('Order').fill(order)
    await page.getByLabel('Amount').fill(amount)
    await page.keyboard.press('Control+Enter')
  }

  beforeAll(async () => {
    mkdirSync(pictures, { recursive: true })
    await shop.deploy()
    await shop.open()
    browser = await chromium.launch()
    page = await browser.newPage({ viewport: { width: 1000, height: 640 } })
    page.setDefaultTimeout(10_000)
    page.on('pageerror', (error) => faults.push(error.message))
    page.on('console', (message) => message.type() === 'error' && !message.text().includes('status of') && faults.push(message.text()))
    const client = await page.context().newCDPSession(page)
    await client.send('WebAuthn.enable')
    await client.send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', ctap2Version: 'ctap2_1', transport: 'internal', hasResidentKey: true, hasUserVerification: true, hasPrf: true, isUserVerified: true, automaticPresenceSimulation: true } })
  })
  afterAll(async () => {
    await browser?.close()
    shop.close()
  })

  it('makes a passkey, and gets the line that lets them in', async () => {
    await page.goto(shop.origin)
    await picture('1-sign-in')
    await page.getByRole('button', { name: "I'm new here" }).click()
    await page.getByLabel('Your name').fill('Maria Silva')
    await page.keyboard.press('Control+Enter')
    line = (await page.locator('pre').textContent()) ?? ''
    expect(line).toMatch(/^maria-silva = "npub1[a-z0-9]{58}"$/)
    await picture('2-join')
  })

  it('says so when they look again before anyone added them', async () => {
    await page.getByRole('button', { name: "I've been added" }).click()
    await page.getByText('Not added yet.').waitFor()
    expect(await page.locator('pre').textContent()).toBe(line)
  })

  it('refunds an order once they are a member', async () => {
    await shop.deploy(line)
    await page.getByRole('button', { name: "I've been added" }).click()
    await page.getByRole('button', { name: 'Support' }).click()
    await page.getByText('Hello maria-silva').waitFor()
    await picture('3-spot')
    await refund('ch_1', '40')
    await page.getByText('Refund of $40').waitFor()
    await picture('4-refunded')
    expect(shop.refunds).toEqual(['charge=ch_1&amount=4000&metadata%5Bby%5D=maria-silva'])
  })

  it('is refused one over the limit and one of no number, and keeps what they typed', async () => {
    await page.getByRole('button', { name: 'Close' }).click()
    await page.getByRole('button', { name: 'Support' }).click()
    await refund('ch_2', '150')
    await page.getByRole('alert').getByText('A refund over $100 needs a lead.').waitFor()
    await page.getByLabel('Amount').fill('abc')
    await page.getByRole('button', { name: 'Refund', exact: true }).click()
    await page.getByRole('alert').getByText('amount must be a number.').waitFor()
    await picture('5-refused')
    expect(await page.getByLabel('Order').inputValue()).toBe('ch_2')
    expect(shop.refunds).toHaveLength(1)
  })

  it('is the same person when they sign in again with the passkey', async () => {
    await page.reload()
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click()
    await page.getByText('Hello maria-silva').waitFor()
    expect(faults).toEqual([])
  })

  it('sees the name that the server knows them by, and the whole key that is beside it in server.toml', async () => {
    await page.goto('about:blank')
    await page.goto(shop.origin)
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click()
    await page.getByRole('button', { name: 'Signed in as maria-silva' }).click()
    const sheet = page.getByRole('main', { name: 'Account' })
    await sheet.getByText('Signed in as maria-silva').waitFor()
    expect(`maria-silva = "${await sheet.getByLabel('Your key').inputValue()}"`).toBe(line)
    await rested(page)
    const startOf = (at: Locator) => at.evaluate((part) => {
      const { getComputedStyle } = globalThis as unknown as { getComputedStyle: (of: unknown) => { paddingLeft: string } }
      return (part as unknown as { getBoundingClientRect: () => { x: number } }).getBoundingClientRect().x + Number.parseFloat(getComputedStyle(part).paddingLeft)
    })
    expect(await startOf(sheet.getByText('The key is public'))).toBe(await startOf(sheet.getByLabel('Your key')))
    await picture('6-account')
    await page.keyboard.press('Escape')
    await sheet.waitFor({ state: 'detached' })
  })

  it('leaves by Sign Out of the account', async () => {
    await page.getByRole('button', { name: 'Signed in as maria-silva' }).click()
    await page.getByRole('button', { name: 'Sign Out' }).click()
    await page.getByRole('button', { name: 'Sign in with a passkey' }).waitFor()
  })

  it('opens in a browser that keeps nothing', async () => {
    const closed = await browser.newPage()
    await closed.addInitScript(() => Object.defineProperty(globalThis, 'localStorage', { get: () => { throw new Error('No storage.') } }))
    await closed.goto(shop.origin)
    await closed.getByRole('button', { name: 'Sign in with a passkey' }).waitFor({ timeout: 3000 })
    await closed.close()
  })
})
