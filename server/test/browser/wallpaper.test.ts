import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import { Site } from './site.ts'

/** A picture of one red point. */
const RED = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==', 'base64')

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('the wallpaper of a board in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page

  const ground = () => page.evaluate(() => {
    const { document, getComputedStyle } = globalThis as unknown as { document: { body: unknown }; getComputedStyle: (of: unknown) => { backgroundImage: string; backgroundColor: string } }
    const { backgroundImage, backgroundColor } = getComputedStyle(document.body)
    return backgroundImage === 'none' ? backgroundColor : backgroundImage
  })
  const swatch = (name: string) => page.locator('.w-side').getByRole('button', { name, exact: true })
  const show = async () => {
    await page.locator('[data-open="openspot.wallpaper"]').click()
    await page.getByRole('complementary', { name: 'Wallpaper' }).waitFor()
  }
  const again = async () => {
    await page.reload()
    await page.locator('.w-card').first().waitFor()
  }

  beforeAll(async () => {
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['orders'] } }, settings: {} }, served: { orders: { handlers: { show: () => [{ frame: '', title: 'Orders' }, { item: '1', title: '#1' }] }, inputs: {}, settings: {}, bindings: {}, databases: {}, toml: 'title = "Orders"\n', title: 'Orders' } } })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    await page?.close()
    page = await (await browser.newContext({ colorScheme: 'dark', viewport: { width: 1280, height: 800 } })).newPage()
    page.setDefaultTimeout(5000)
    await page.goto(site.origin)
    await page.locator('.w-card').first().waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('changes at a press, stays after a reload, and goes back to the flat ground', async () => {
    const plain = await ground()
    await show()
    expect(await swatch('None').getAttribute('aria-pressed')).toBe('true')
    await swatch('Navy').click()
    expect([await ground(), await swatch('Navy').getAttribute('aria-pressed')]).toEqual(['rgb(38, 56, 92)', 'true'])
    await swatch('Dusk').click()
    expect(await ground()).toContain('linear-gradient')
    await again()
    expect(await ground()).toContain('linear-gradient')
    await show()
    await swatch('None').click()
    expect(await ground()).toBe(plain)
    await page.keyboard.press('Escape')
    await page.locator('.w-side').waitFor({ state: 'detached' })
  })

  it('shows a photo that the server sends', async () => {
    await show()
    const [answer] = await Promise.all([page.waitForResponse(/wallpapers\/mountain\.webp/).catch(() => undefined), swatch('Mountain').click()])
    if (answer) expect(answer.status()).toBe(200)
    expect(await ground()).toContain('/wallpapers/mountain.webp')
  })

  it("takes a person's own colour and photo, keeps both in the browser, and sends the server nothing", async () => {
    const sent: string[] = []
    page.on('request', (request) => request.method() !== 'GET' && !request.postData()?.includes('openspot.panel.open') && sent.push(request.url()))
    await show()
    await page.locator('[data-wall-color]').fill('#102030')
    expect(await ground()).toBe('rgb(16, 32, 48)')
    await page.locator('[data-wall-photo]').setInputFiles({ name: 'red.png', mimeType: 'image/png', buffer: RED })
    await swatch('Your photo').waitFor()
    expect(await ground()).toContain('data:image/jpeg')
    await again()
    expect(await ground()).toContain('data:image/jpeg')
    await show()
    await page.getByRole('button', { name: 'Remove Your Photo' }).click()
    expect([await ground(), await swatch('Your photo').count(), await swatch('Your color').count()]).toEqual(['rgb(28, 28, 30)', 0, 1])
    expect(sent).toEqual([])
  })

  it('says so when it cannot read a picture, and keeps the wallpaper', async () => {
    await show()
    await swatch('Navy').click()
    await page.locator('[data-wall-photo]').setInputFiles({ name: 'no.png', mimeType: 'image/png', buffer: Buffer.from('no') })
    await page.getByRole('alert').getByText("can't read that picture").waitFor()
    expect(await ground()).toBe('rgb(38, 56, 92)')
  })

  it('keeps the words of a card readable over white and over black', async () => {
    const contrasts: number[] = []
    for (const scheme of ['dark', 'light'] as const) {
      await page.emulateMedia({ colorScheme: scheme })
      await show()
      for (const under of ['#ffffff', '#000000']) {
        await page.locator('[data-wall-color]').fill(under)
        contrasts.push(await page.evaluate((behind) => {
          const view = globalThis as unknown as { document: { querySelector: (at: string) => unknown }; getComputedStyle: (of: unknown) => { backgroundColor: string; color: string } }
          const numbers = (text: string) => (text.match(/[\d.]+/g) ?? []).map(Number)
          const card = view.getComputedStyle(view.document.querySelector('.w-seek'))
          const [r, g, b, alpha = 1] = numbers(card.backgroundColor)
          const light = (rgb: number[]) => rgb.slice(0, 3).map((each) => each / 255).map((each) => (each <= 0.04045 ? each / 12.92 : ((each + 0.055) / 1.055) ** 2.4)).reduce((sum, each, at) => sum + each * [0.2126, 0.7152, 0.0722][at], 0)
          const [ground, ink] = [light([r, g, b].map((each) => each * alpha + behind * (1 - alpha))), light(numbers(card.color))]
          return (Math.max(ground, ink) + 0.05) / (Math.min(ground, ink) + 0.05)
        }, under === '#ffffff' ? 255 : 0))
      }
      await page.keyboard.press('Escape')
    }
    expect(Math.min(...contrasts)).toBeGreaterThan(4.5)
  })

  it('has the name of the server in a corner at the bottom, apart from the search', async () => {
    const [name, field] = (await Promise.all(['.w-host', '.w-seek'].map((at) => page.locator(at).boundingBox()))).map((box) => box ?? { x: 0, y: 0, width: 0, height: 0 })
    expect([name.x, name.y + name.height, Math.round(field.x + field.width / 2)]).toEqual([16, 784, 640])
    expect(await page.locator('.w-host').innerText()).toBe(new URL(site.origin).host)
  })
})
