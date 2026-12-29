import { mkdirSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers, Served } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

let stock = 7
const spot = (title: string, handlers: Handlers, sizes?: Served['sizes']): Served => ({ handlers, inputs: { take: {} }, settings: {}, bindings: {}, toml: `title = "${title}"\n`, title, sizes })
const said = (words: string) => () => `frame=\ndetail=${words}\n\nitem=one\ntitle=${words} inside\n`
const served: Record<string, Served> = {
  a: spot('Alpha', { show: said('first') }),
  b: spot('Beta', { show: () => `frame=\ndetail=${stock} left\n\nitem=take\ntitle=Take one\naction=take\n`, take: () => String(stock-- && '') }, ['strip', 'large']),
  c: spot('Gamma', { show: () => { throw new Error('Gamma is asleep.') } }, ['small', 'wide']),
  d: spot('Delta', { show: () => 'frame=\n\nnumber=n\nvariant=ring\ntitle=Full\nvalue=40\nmax=100\nunit=%\nclass=card:flex\n' }, ['square']),
}
const pictures = fileURLToPath(new URL('../../.temp/', import.meta.url))

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('the board in %s', (name, engine) => {
  const site = new Site({})
  let browser: Browser
  let page: Page
  const faults: string[] = []
  const card = (id: string) => page.locator(`[data-card="${id}"]`)
  /** Waits for the next drawing of the page, then until every motion on it has ended. */
  const rest = () => page.evaluate(async () => {
    const { document, requestAnimationFrame } = globalThis as unknown as { document: { getAnimations: () => { finished: Promise<unknown> }[] }; requestAnimationFrame: (run: () => void) => void }
    await new Promise<void>((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => resolve())))
    await Promise.allSettled(document.getAnimations().map(({ finished }) => finished))
  })
  /** The row and the column of each card, by the points it lies at once it rests. */
  const cells = async () => {
    await rest()
    const all = await page.locator('[data-card]').evaluateAll((cards) => (cards as unknown as { dataset: { card: string }; offsetTop: number; offsetLeft: number }[]).map((one) => [one.dataset.card, `${one.offsetTop / 76} ${one.offsetLeft / 75}`] as const))
    return Object.fromEntries(all)
  }
  const drag = async (from: { x: number; y: number }, x: number, y: number) => {
    await page.mouse.move(from.x, from.y)
    await page.mouse.down()
    await page.mouse.move(from.x + x / 2, from.y + y / 2)
    await page.mouse.move(from.x + x, from.y + y)
  }
  const boxOf = async (id: string) => (await card(id).boundingBox()) ?? { x: 0, y: 0, width: 0, height: 0 }
  const middle = async (id: string) => {
    const box = await boxOf(id)
    return { x: box.x + box.width / 2, y: box.y + box.height / 2 }
  }

  beforeAll(async () => {
    mkdirSync(pictures, { recursive: true })
    site.worker = server({ members: {}, roles: { anyone: { members: [], can: Object.keys(served) } }, settings: {} } as never, served)
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    page = await (await browser.newContext({ viewport: { width: 700, height: 640 }, reducedMotion: 'no-preference' })).newPage()
    page.setDefaultTimeout(10_000)
    page.on('pageerror', (error) => faults.push(error.message))
    await page.goto(site.origin)
    await card('d').getByText('40').waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('shows each spot as a live card at its own size, and why one has none', async () => {
    expect(await cells()).toEqual({ a: '0 0', b: '0 2', c: '0 6', d: '1 0' })
    await card('a').getByText('first').waitFor()
    await card('b').getByText(`${stock} left`).waitFor()
    expect(await card('c').getByRole('button').getAttribute('aria-label')).toBe('Gamma, Gamma is asleep.')
    await page.screenshot({ path: `${pictures}board-${name}.png` })
  })

  it('opens a spot over its card, and the card says what is new once it is closed', async () => {
    const before = stock
    await card('b').click()
    await page.getByRole('button', { name: 'Take one' }).click()
    await expect.poll(() => stock).toBe(before - 1)
    await page.keyboard.press('Escape')
    await card('b').getByText(`${before - 1} left`).waitFor()
    await page.locator('[data-card="b"].w-chosen').waitFor()
    await page.keyboard.press('ArrowLeft')
    await page.keyboard.press('Enter')
    await page.getByRole('heading', { name: 'Alpha' }).waitFor()
    await page.mouse.click(5, 600)
    await page.getByRole('heading', { name: 'Alpha' }).waitFor({ state: 'detached' })
  })

  it('takes a card from size to size on the grid as its corner is pulled while the key is held, with the corner on it', async () => {
    const box = await boxOf('a')
    await page.mouse.move(box.x + 20, box.y + 20)
    const key = (await page.evaluate(() => /Mac/.test(navigator.userAgent))) ? 'Meta' : 'Control'
    await page.keyboard.down(key)
    await page.locator('.w-arranging').waitFor()
    const pulledTo = async (x: number) => {
      await page.mouse.move(x, box.y + box.height - 4)
      await rest()
      const [{ x: left, width }, grip] = [await boxOf('a'), await page.locator('[data-card="a"] .w-grip').boundingBox()]
      expect(Math.abs((grip?.x ?? 0) + (grip?.width ?? 0) - left - width - 4)).toBeLessThanOrEqual(1)
      return Math.round(width)
    }
    await drag({ x: box.x + box.width - 4, y: box.y + box.height - 4 }, -20, 0)
    expect([await pulledTo(box.x + box.width - 24), await pulledTo(box.x + 70), await pulledTo(box.x + box.width - 10)]).toEqual([139, 64, 139])
    expect(await page.locator('.w-landing').count()).toBe(0)
    await page.mouse.up()
    await page.keyboard.up(key)
  })

  it('shows the free cells and the place of a moved card under the cards', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    const free = await page.locator('.w-free').count()
    expect(free).toBeGreaterThan(0)
    await drag(await middle('d'), 75, 76)
    await rest()
    const [landing, card] = await Promise.all([page.locator('.w-landing').boundingBox(), boxOf('d')])
    expect(landing?.width).toBeLessThanOrEqual(card.width)
    const isUnder = await page.locator('.w-cards').evaluate((cards) => {
      const all = [...(cards as unknown as { children: { className: string }[] }).children].map(({ className }) => className)
      return Math.max(all.lastIndexOf('w-free'), all.lastIndexOf('w-landing')) < all.findIndex((name) => name.startsWith('w-card'))
    })
    expect(isUnder).toBe(true)
    await page.screenshot({ path: `${pictures}board-moving-${name}.png` })
    await page.mouse.up()
    await page.getByRole('button', { name: 'Done' }).click()
    expect(await page.locator('.w-free, .w-landing').count()).toBe(0)
  })

  it('goes to a new size through the sizes between, with its corner on it, and never puts a card in the page again', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    await rest()
    await page.evaluate(() => {
      const { document, MutationObserver, window } = globalThis as unknown as { document: { querySelector: (at: string) => object }; MutationObserver: new (run: (changes: { addedNodes: Iterable<{ className?: string }> }[]) => void) => { observe: (on: object, what: object) => void }; window: { again: number } }
      window.again = 0
      new MutationObserver((changes) => { for (const { addedNodes } of changes) window.again += [...addedNodes].filter(({ className }) => className?.startsWith('w-card')).length }).observe(document.querySelector('.w-cards'), { childList: true })
    })
    const box = await boxOf('a')
    await page.mouse.move(box.x + box.width - 4, box.y + box.height - 4)
    await page.mouse.down()
    const widths = await page.evaluate(async ([x, y]) => {
      type Part = { getBoundingClientRect: () => { width: number; right: number }; getAnimations: () => { currentTime: number; pause: () => void; play: () => void }[] }
      const { document, dispatchEvent, PointerEvent } = globalThis as unknown as { document: { querySelector: (at: string) => Part }; dispatchEvent: (event: object) => void; PointerEvent: new (type: string, init: object) => object }
      for (const by of [10, 70]) dispatchEvent(new PointerEvent('pointermove', { pointerId: 1, clientX: x - by, clientY: y, bubbles: true }))
      const [card, face] = [document.querySelector('[data-card="a"]'), document.querySelector('[data-card="a"] .f-card')]
      const motions = [card, face].flatMap((part) => part.getAnimations())
      for (const motion of motions) motion.pause()
      return [0, 60, 120, 240].map((time) => {
        for (const motion of motions) motion.currentTime = time
        return [card, face].map((part) => Math.round(part.getBoundingClientRect().width))
      })
    }, [box.x + box.width - 4, box.y + box.height - 4] as const)
    expect(widths.map(([card, face]) => Math.abs(card - face) <= 1)).toEqual([true, true, true, true])
    expect(widths[0][0]).toBe(139)
    expect(widths[1][0]).toBeGreaterThan(widths[2][0])
    expect(widths[2][0]).toBeGreaterThan(widths[3][0])
    await page.mouse.up()
    await drag(await middle('d'), 75, 76)
    await drag(await middle('d'), 150, 0)
    await page.mouse.up()
    expect(await page.evaluate(() => (globalThis as unknown as { again: number }).again)).toBe(0)
  })

  it('moves and resizes a card in Edit, keeps that for the next visit, and takes it back', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    await rest()
    const start = await cells()
    const { width } = await boxOf('d')
    const step = (width / 139) * 75
    await drag(await middle('d'), step, step)
    await page.locator('.w-landing').waitFor()
    await page.mouse.up()
    expect(await cells()).toEqual({ ...start, d: '2 1' })
    const box = await boxOf('a')
    await drag({ x: box.x + box.width - 4, y: box.y + box.height - 4 }, -step, 0)
    await page.mouse.up()
    await rest()
    expect(Math.round((await boxOf('a')).width / (width / 139))).toBe(64)
    const arranged = await cells()
    await page.reload()
    await card('d').getByText('40').waitFor()
    expect(await cells()).toEqual(arranged)
    await page.getByRole('button', { name: 'Edit' }).click()
    await page.getByRole('button', { name: 'Reset' }).click()
    expect(await cells()).toEqual(start)
    await page.keyboard.press('Control+z')
    expect(await cells()).toEqual(arranged)
  })

  it('hides a spot and shows it again, by its card or by the list', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    await card('a').getByRole('button', { name: 'Hide Alpha' }).click()
    await page.getByRole('heading', { name: 'Hidden (1)' }).waitFor()
    expect(Object.keys(await cells())).toEqual(['b', 'c', 'd'])
    for (const title of ['Beta', 'Gamma', 'Delta']) await page.locator('.w-edit').getByRole('button', { name: `Hide ${title}` }).click()
    await page.getByText('Every spot is hidden.').waitFor()
    await page.locator('.w-edit').getByRole('button', { name: 'Show Alpha' }).click()
    await card('a').getByText('first').waitFor()
    await page.getByRole('button', { name: 'Done' }).click()
    expect(await cells()).toEqual({ a: '0 0' })
  })

  it('arranges while the key is held, and opens no spot by it', async () => {
    const key = (await page.evaluate(() => /Mac/.test(navigator.userAgent))) ? 'Meta' : 'Control'
    await page.keyboard.down(key)
    await page.locator('.w-arranging').waitFor()
    await drag(await middle('d'), 75, 76)
    await page.mouse.up()
    await page.keyboard.up(key)
    expect((await cells()).d).toBe('2 1')
    expect(await page.locator('.w-arranging, .w-sheet').count()).toBe(0)
    await drag(await middle('a'), 75, 76)
    await page.keyboard.press('Escape')
    await page.mouse.up()
    expect((await cells()).a).toBe('0 0')
  })

  it('puts a held card back on Escape, and moves the chosen one with Shift and an arrow', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    await rest()
    const start = await cells()
    await drag(await middle('d'), 75, 76)
    await page.keyboard.press('Escape')
    await page.mouse.up()
    expect(await cells()).toEqual(start)
    await page.locator('.w-find').focus()
    await page.keyboard.press('ArrowDown')
    await page.locator('[data-card="d"].w-chosen').waitFor()
    await page.keyboard.press('Shift+ArrowDown')
    expect((await cells()).d).toBe('2 0')
    expect(await page.locator('.w-edit').count()).toBe(1)
  })

  it.runIf(name === 'Chromium')('moves a card under a finger that rests on it, and scrolls under one that does not', async () => {
    const context = await browser.newContext({ viewport: { width: 375, height: 420 }, hasTouch: true, isMobile: true })
    page = await context.newPage()
    await page.goto(site.origin)
    await card('d').getByText('40').waitFor()
    await page.getByRole('button', { name: 'Edit' }).tap()
    const start = await cells()
    const finger = await context.newCDPSession(page)
    const touch = (type: 'touchStart' | 'touchMove' | 'touchEnd', at?: { x: number; y: number }) => finger.send('Input.dispatchTouchEvent', { type, touchPoints: at ? [at] : [] })
    const swipe = async (rest: number) => {
      const from = await middle('a')
      await touch('touchStart', from)
      await page.waitForTimeout(rest)
      for (let y = 10; y <= 80; y += 10) await touch('touchMove', { x: from.x, y: from.y + (rest ? y : -y) })
      await touch('touchEnd')
    }
    await swipe(350)
    expect((await cells()).a).toBe('1 0')
    await page.getByRole('button', { name: 'Undo' }).tap()
    expect(await cells()).toEqual(start)
    await swipe(0)
    expect(await cells()).toEqual(start)
    expect(await page.locator('.w-stage').evaluate((stage) => (stage as unknown as { scrollTop: number }).scrollTop)).toBeGreaterThan(0)
  })

  it('fits four columns to a phone, with no scroll sideways', async () => {
    await page.setViewportSize({ width: 375, height: 700 })
    expect(Object.values(await cells()).every((cell) => Number(cell.split(' ')[1]) < 4)).toBe(true)
    const { x, width } = await boxOf('b')
    expect([Math.round(x), Math.round(width)]).toEqual([16, 343])
    const [seek, edit] = await Promise.all(['.w-seek', '[data-act="edit"]'].map((at) => page.locator(at).boundingBox()))
    expect([seek?.y, (edit?.y ?? 0) > 600, (edit?.x ?? 0) > 187]).toEqual([12, true, true])
    const heights = await page.locator('[data-card]').evaluateAll((all) => all.map((each) => (each as unknown as { offsetHeight: number }).offsetHeight))
    expect(heights.filter((height) => ![64, 140].includes(height))).toEqual([])
    await page.getByRole('button', { name: 'Edit' }).click()
    await rest()
    await page.screenshot({ path: `${pictures}board-phone-${name}.png` })
    expect(await page.locator('html').evaluate((html) => (html as unknown as { scrollWidth: number }).scrollWidth)).toBe(375)
    expect(faults).toEqual([])
  })
})
