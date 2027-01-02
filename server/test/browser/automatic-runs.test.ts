import { mkdirSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { type Browser, chromium, type Page } from 'playwright'
import { afterAll, beforeAll, expect, it } from 'vitest'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'
import { joined } from './joined.ts'

const PORT = 8797
const pictures = fileURLToPath(new URL('../../.temp/', import.meta.url))
const house = new CloudflareHouse(fileURLToPath(new URL('../automatic/fixture/nights', import.meta.url)))
let browser: Browser

const picture = async (page: Page, name: string) => {
  await page.waitForTimeout(400)
  await page.screenshot({ path: `${pictures}${name}.png` })
}

beforeAll(async () => {
  mkdirSync(pictures, { recursive: true })
  await house.start('', 0, PORT)
  browser = await chromium.launch()
})
afterAll(async () => {
  await browser?.close()
  await house.stop()
})

it('a lead sees in the browser why a webhook failed, and runs a schedule now', async () => {
  const { page, line } = await joined(browser, PORT, 'maria')
  await house.start(`[members]\n${line}\n[roles.lead]\nmembers = ["maria"]\n`, 0, PORT)
  await house.call('/spots/orders/webhook', { method: 'POST', body: '{}' })
  await page.getByRole('button', { name: "I've been added" }).click()
  await page.getByRole('button', { name: 'Orders' }).click()
  await page.getByRole('button', { name: /Automatic Runs/ }).click()
  await page.getByRole('button', { name: /^Webhook .*Wrong signature/ }).waitFor()
  await picture(page, '9-runs')
  await page.getByRole('button', { name: 'Close' }).click()
  await page.getByRole('button', { name: 'Report' }).click()
  await page.getByText('Next at').waitFor()
  await picture(page, '10-times')
  await page.getByRole('button', { name: /0 2 \* \* \*/ }).click()
  await page.getByRole('button', { name: 'Run Now' }).waitFor()
  await picture(page, '11-time')
  await page.getByRole('button', { name: 'Run Now' }).click()
  await page.getByText('Started by').waitFor()
  await picture(page, '12-run')
  expect(await page.getByText('maria').count()).toBeGreaterThan(0)
})
