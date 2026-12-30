import { mkdirSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { type Browser, chromium, type Page } from 'playwright'
import { afterAll, beforeAll, expect, it } from 'vitest'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'

const PORT = 8796
const pictures = fileURLToPath(new URL('../../.temp/', import.meta.url))
const house = new CloudflareHouse(fileURLToPath(new URL('../fixture/shop', import.meta.url)))
let browser: Browser

const picture = (page: Page, name: string) => page.screenshot({ path: `${pictures}${name}.png` })

/** A page of a new person `name`, with a passkey of their own, and the line that lets them in. */
async function joined(name: string): Promise<{ page: Page; line: string }> {
  const page = await (await browser.newContext({ viewport: { width: 1000, height: 640 } })).newPage()
  page.setDefaultTimeout(6000)
  const client = await page.context().newCDPSession(page)
  await client.send('WebAuthn.enable')
  await client.send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', ctap2Version: 'ctap2_1', transport: 'internal', hasResidentKey: true, hasUserVerification: true, hasPrf: true, isUserVerified: true, automaticPresenceSimulation: true } })
  await page.goto(`http://localhost:${PORT}`)
  await page.getByRole('button', { name: "I'm new here" }).click()
  await page.getByLabel('Your name').fill(name)
  await page.getByRole('button', { name: 'Make a passkey' }).click()
  return { page, line: (await page.locator('pre').textContent()) ?? '' }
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

it('a manager approves in the browser what a teammate asked for there', async () => {
  const [alice, maria] = [await joined('alice'), await joined('maria')]
  await house.start(`[members]\n${alice.line}\n${maria.line}\n[roles.support]\nmembers = ["alice"]\n[roles.manager]\nmembers = ["maria"]\n`, 0, PORT)
  for (const { page } of [alice, maria]) {
    await page.getByRole('button', { name: "I've been added" }).click()
    await page.getByRole('button', { name: 'Support' }).click()
    await page.getByText('Hello').waitFor()
  }
  await alice.page.getByRole('button', { name: 'Refund an order' }).click()
  await alice.page.getByLabel('Order').fill('ch_1')
  await alice.page.keyboard.press('Control+Enter')
  await alice.page.getByText('Waiting for approval').first().waitFor()
  await alice.page.waitForTimeout(400)
  await picture(alice.page, '6-asked')
  expect(await alice.page.getByText('done').count()).toBe(0)
  await maria.page.getByRole('button', { name: 'Close' }).click()
  await maria.page.getByRole('button', { name: 'Support' }).click()
  await maria.page.getByRole('button', { name: /Waiting \(1\)/ }).click()
  await maria.page.getByRole('button', { name: 'Approve' }).waitFor()
  await maria.page.waitForTimeout(400)
  await picture(maria.page, '7-approve')
  expect((await maria.page.locator('.w-sheet .w-button .f-title').allTextContents()).slice(-2)).toEqual(['Reject…', 'Approve'])
  expect(house.refunds).toEqual([])
  await maria.page.getByRole('button', { name: 'Approve' }).click()
  await maria.page.getByText('Done').first().waitFor()
  await picture(maria.page, '8-done')
  expect(house.refunds).toHaveLength(1)
  await alice.page.getByRole('button', { name: 'Close' }).click()
  await alice.page.getByRole('button', { name: 'Support' }).click()
  await alice.page.getByText('Hello alice').waitFor()
  expect(await alice.page.getByText('Waiting').count()).toBe(0)
})
