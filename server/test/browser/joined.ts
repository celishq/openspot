import type { Browser, Page } from 'playwright'

/** A page of a new person `name` on the server at `port`, with a passkey of their own, and the line that lets them in. */
export async function joined(browser: Browser, port: number, name: string): Promise<{ page: Page; line: string }> {
  const page = await (await browser.newContext({ viewport: { width: 1000, height: 640 } })).newPage()
  page.setDefaultTimeout(6000)
  const client = await page.context().newCDPSession(page)
  await client.send('WebAuthn.enable')
  await client.send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', ctap2Version: 'ctap2_1', transport: 'internal', hasResidentKey: true, hasUserVerification: true, hasPrf: true, isUserVerified: true, automaticPresenceSimulation: true } })
  await page.goto(`http://localhost:${port}`)
  await page.getByRole('button', { name: "I'm new here" }).click()
  await page.getByLabel('Your name').fill(name)
  await page.getByRole('button', { name: 'Make a passkey' }).click()
  return { page, line: (await page.locator('pre').textContent()) ?? '' }
}
