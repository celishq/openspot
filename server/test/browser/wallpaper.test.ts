import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import { hexKey } from '../../src/nostr/key.ts'
import { joined } from './joined.ts'
import { Site } from './site.ts'

/** What a page has and this file, which runs beside it, has no types of. */
type Dom = any

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('the wallpaper of a board in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page

  const ground = () => page.evaluate(() => {
    const { document, getComputedStyle } = globalThis as unknown as { document: { body: unknown }; getComputedStyle: (of: unknown) => { backgroundImage: string; backgroundColor: string } }
    const { backgroundImage, backgroundColor } = getComputedStyle(document.body)
    return backgroundImage === 'none' ? backgroundColor : backgroundImage
  })
  /** A file of one point of `color`, which may be clear. */
  const picture = async (color: string) => {
    const url = await page.evaluate((fill) => {
      const canvas = (globalThis as Dom).document.createElement('canvas')
      canvas.width = canvas.height = 1
      const drawing = canvas.getContext('2d')
      drawing.fillStyle = fill
      drawing.fillRect(0, 0, 1, 1)
      return canvas.toDataURL('image/png') as string
    }, color)
    return { name: 'picture.png', mimeType: 'image/png', buffer: Buffer.from(url.split(',')[1], 'base64') }
  }
  /** The color of the middle of the photo under the page. */
  const middle = () => page.evaluate(async () => {
    const { document, Image } = globalThis as Dom
    const photo = new Image()
    photo.src = /url\("(.*?)"\)/.exec(document.body.style.background)?.[1]
    await photo.decode()
    const canvas = document.createElement('canvas')
    canvas.width = canvas.height = 1
    const drawing = canvas.getContext('2d')
    drawing.drawImage(photo, 0, 0, 1, 1)
    return [...drawing.getImageData(0, 0, 1, 1).data].slice(0, 3).map((each: number) => Math.round(each / 255)).join(' ')
  })
  const field = () => page.locator('[data-file="openspot.wallpaper"]')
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
    await field().setInputFiles(await picture('#f00'))
    await swatch('Your photo').waitFor()
    expect(await ground()).toContain('data:image/jpeg')
    await again()
    expect(await ground()).toContain('data:image/jpeg')
    await show()
    await page.getByRole('button', { name: 'Remove Your Photo' }).click()
    expect([await ground(), await swatch('Your photo').count(), await swatch('Your color').count()]).toEqual(['rgb(28, 28, 30)', 0, 1])
    expect(sent).toEqual([])
  })

  it('puts a picture that is clear on white', async () => {
    await show()
    await field().setInputFiles(await picture('rgb(0 0 0 / 0)'))
    await swatch('Your photo').waitFor()
    expect(await middle()).toBe('1 1 1')
  })

  it('takes a photo that is dropped on the list', async () => {
    await show()
    const { buffer } = await picture('#0f0')
    await page.evaluate((base64) => {
      const { document, DataTransfer, DragEvent, File, atob } = globalThis as Dom
      const dataTransfer = new DataTransfer()
      dataTransfer.items.add(new File([Uint8Array.from(atob(base64), (each: string) => each.charCodeAt(0))], 'green.png', { type: 'image/png' }))
      document.querySelector('.w-side h2').dispatchEvent(new DragEvent('drop', { bubbles: true, cancelable: true, dataTransfer }))
    }, buffer.toString('base64'))
    await swatch('Your photo').waitFor()
    expect(await middle()).toBe('0 1 0')
  })

  it('keeps no older photo when the browser has no room for the new one', async () => {
    await show()
    await field().setInputFiles(await picture('#f00'))
    await swatch('Your photo').waitFor()
    await page.evaluate(() => {
      const { Storage } = globalThis as Dom
      const { setItem } = Storage.prototype
      Storage.prototype.setItem = function (name: string, text: string) {
        if (text.startsWith('data:')) throw new Error('full')
        setItem.call(this, name, text)
      }
    })
    await field().setInputFiles(await picture('#00f'))
    await page.getByRole('alert').getByText('no room to keep your photo').waitFor()
    expect(await middle()).toBe('0 0 1')
    await again()
    expect(await ground()).toBe('rgb(28, 28, 30)')
  })

  it('says so when it cannot read a picture, and keeps the wallpaper', async () => {
    await show()
    await swatch('Navy').click()
    await field().setInputFiles({ name: 'no.png', mimeType: 'image/png', buffer: Buffer.from('no') })
    await page.getByRole('alert').getByText("can't read that picture").waitFor()
    expect(await ground()).toBe('rgb(38, 56, 92)')
  })

  it('keeps each word readable over white and over black, small ones on a row too', async () => {
    const contrasts: number[] = []
    for (const scheme of ['dark', 'light'] as const) {
      await page.emulateMedia({ colorScheme: scheme })
      await show()
      for (const under of ['#ffffff', '#000000']) {
        await page.locator('[data-wall-color]').fill(under)
        contrasts.push(...await page.evaluate((behind) => {
          const { document, getComputedStyle } = globalThis as Dom
          const over = (color: string, ground: number[]) => {
            const [r, g, b, alpha = 1] = (color.match(/[\d.]+/g) ?? []).map(Number)
            return [r, g, b].map((each, at) => each * alpha + ground[at] * (1 - alpha))
          }
          const light = (rgb: number[]) => rgb.map((each) => each / 255).map((each) => (each <= 0.04045 ? each / 12.92 : ((each + 0.055) / 1.055) ** 2.4)).reduce((sum, each, at) => sum + each * [0.2126, 0.7152, 0.0722][at], 0)
          const contrast = (color: string, ground: number[]) => {
            const [one, other] = [light(over(color, ground)), light(ground)]
            return (Math.max(one, other) + 0.05) / (Math.min(one, other) + 0.05)
          }
          const card = over(getComputedStyle(document.querySelector('.w-seek')).backgroundColor, [behind, behind, behind])
          const row = over(getComputedStyle(document.querySelector('.w-adds')).backgroundColor, card)
          const [words, small] = ['.w-seek', '.w-help'].map((at) => getComputedStyle(document.querySelector(at)).color)
          return [contrast(words, card), contrast(small, card), contrast(small, row)]
        }, under === '#ffffff' ? 255 : 0))
      }
      await page.keyboard.press('Escape')
    }
    expect(contrasts).toHaveLength(12)
    expect(Math.min(...contrasts)).toBeGreaterThan(4.5)
  })

  it('has the name of the server in a corner at the bottom, apart from the search', async () => {
    const [name, field] = (await Promise.all(['.w-host', '.w-seek'].map((at) => page.locator(at).boundingBox()))).map((box) => box ?? { x: 0, y: 0, width: 0, height: 0 })
    expect([name.x, name.y + name.height, Math.round(field.x + field.width / 2)]).toEqual([16, 784, 640])
    expect(await page.locator('.w-host').innerText()).toBe(new URL(site.origin).host)
  })
})

it('shows each person their own wallpaper, and none at the door', async () => {
  const served = { orders: { handlers: { show: () => [{ frame: '', title: 'Orders' }] }, inputs: {}, settings: {}, bindings: {}, databases: {}, toml: 'title = "Orders"\n', title: 'Orders' } }
  const site = new Site()
  site.worker = server({ config: { members: {}, roles: {}, settings: {} }, served })
  await site.open()
  const browser = await chromium.launch()
  try {
    const { page, line } = await joined(browser, Number(new URL(site.origin).port), 'Maria')
    site.worker = server({ config: { members: { maria: hexKey(/npub1[a-z0-9]+/.exec(line)?.[0] ?? '') }, roles: { all: { members: ['maria'], can: ['orders'] } }, settings: {} }, served })
    await page.getByRole('button', { name: "I've been added" }).click()
    await page.locator('[data-open="openspot.wallpaper"]').click()
    await page.getByRole('button', { name: 'Navy', exact: true }).click()
    const isWalled = () => page.locator('html.w-walled').count()
    expect(await isWalled()).toBe(1)
    await page.reload()
    await page.getByRole('button', { name: 'Sign in with a passkey' }).waitFor()
    expect(await isWalled()).toBe(0)
    await page.getByRole('button', { name: 'Sign in with a passkey' }).click()
    await page.locator('html.w-walled').waitFor()
  } finally {
    await browser.close()
    site.close()
  }
})
