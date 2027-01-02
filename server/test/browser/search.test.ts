import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers, Served } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))
const spot = (title: string, handlers: Handlers, isSearched = true, sizes?: Served['sizes']): Served => ({ sizes, handlers, inputs: { cancel: {} }, settings: {}, bindings: {}, toml: `title = "${title}"\n[actions.cancel]\ntitle = "Clean up"\n`, title, isSearched })

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('a search in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let asked: string[]
  let cancelled: unknown[]
  const card = (id: string) => page.locator(`[data-card="${id}"] .w-face`)
  const row = (name: string | RegExp) => page.locator('.w-result').filter({ has: page.locator('.f-title', { hasText: typeof name === 'string' ? new RegExp(`^${name}$`) : name }) }).locator('.w-face')
  const titles = () => page.locator('.w-result .f-title').allTextContents()
  const chosen = (name: string) => page.locator('.w-chosen').getByText(name, { exact: true }).waitFor()
  const sheet = (name: string) => page.locator('.w-sheet').getByRole('heading', { name })
  const orders: Handlers = {
    show: ({ 'openspot.route': route }) => (route ? `frame=\nclass=gap-inner\ntitle=Order ${route}\n\nitem=x\ntitle=Paid\n\nbutton=keep\ntitle=Keep\naction=route push 7\n\nbutton=cancel\ntitle=Cancel\n` : 'item=all\ntitle=Every order\n'),
    search: async ({ 'openspot.query': query }) => {
      asked.push(String(query))
      if (query === 'slow') await pause(700)
      if (query === 'nobody') return ''
      return [...Array.from({ length: query === 'many' ? 8 : 2 }, (_, at) => ({ item: `${at + 1}`, title: `${query} ${at + 1}`, action: `route push ${at + 1}` })), { button: 'cancel', title: 'Cancel it', scope: 'item' }]
    },
    cancel: ({ 'openspot.item': item }) => void cancelled.push(item),
  }

  beforeAll(async () => {
    const served = {
      orders: spot('Orders', orders),
      broken: spot('Refunds', { show: () => 'item=a\n', search: ({ 'openspot.query': query }) => { if (query === 'nobody') return ''; throw new Error('Stripe is away.') } }),
      quiet: spot('Notes', { show: () => 'item=a\ntitle=A note\n', search: () => { throw new Error('Never asked.') } }, false, ['large']),
    }
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: Object.keys(served) } }, settings: {} } as never, served })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    ;[asked, cancelled] = [[], []]
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
    await page.goto(site.origin)
    await card('orders').waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('lines its results up with its field', async () => {
    await page.locator('.w-find').fill('maria')
    await row('maria 1').waitFor()
    const middle = async (at: string) => { const box = await page.locator(at).first().boundingBox(); return box ? box.x + box.width / 2 : 0 }
    const left = async (at: string) => (await page.locator(at).first().boundingBox())?.x
    expect(await middle('.w-result .f-glyph')).toBe(await middle('.w-seek-icon'))
    expect(await left('.w-result .f-title')).toBe(await left('.w-find'))
  })

  it('keeps its field beside the name of the server, over the middle of the board', async () => {
    const boxes = await Promise.all(['.w-bar b', '.w-seek'].map((at) => page.locator(at).boundingBox()))
    const [name, field] = boxes.map((box) => box ?? { x: 0, y: 0, width: 0, height: 0 })
    expect([name.width > 0, field.x >= name.x + name.width, Math.round(field.x + field.width / 2)]).toEqual([true, true, 640])
  })

  it('finds the spots of the page by their names and by what a person wants of them', async () => {
    await page.locator('.w-find').fill('sign out')
    await page.locator('.w-results [data-open="openspot.account"]').waitFor()
    await page.locator('.w-find').fill('edit')
    await page.locator('.w-results [data-open="openspot.edit-board"]').waitFor()
    await expect.poll(async () => { await page.keyboard.press('Enter'); return page.locator('.w-edit').count() }).toBe(1)
    expect([await page.locator('.w-find').inputValue(), await page.locator('.w-results').count()]).toEqual(['', 0])
    await page.keyboard.press('Escape')
    await page.locator('.w-edit').waitFor({ state: 'detached' })
  })

  it('has the focus from the start, while the arrows move a ring over the cards and Return opens the one it is on', async () => {
    await page.locator('.w-find:focus').waitFor()
    await page.locator('[data-card="orders"].w-chosen').waitFor()
    await page.keyboard.press('ArrowRight')
    await page.locator('[data-card="broken"].w-chosen').waitFor()
    await page.keyboard.press('ArrowLeft')
    await page.keyboard.press('Enter')
    await sheet('Orders').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-find:focus').waitFor()
    await page.locator('[data-card="orders"].w-chosen').waitFor()
  })

  it('starts at a letter, asks once when typing stops, and shows what each spot found or why it could not look', async () => {
    await page.keyboard.type('maria')
    await row('maria 1').waitFor()
    expect([await page.getByLabel('Search every spot').inputValue(), asked]).toEqual(['maria', ['maria']])
    expect(await titles()).toEqual(['maria 1', 'maria 2', 'Refunds'])
    await page.locator('.w-result').getByText('Stripe is away.').waitFor()
    expect(await page.locator('.w-board').count()).toBe(0)
    expect(page.url()).not.toContain('maria')
  })

  it('opens the first row at Return, goes back to the results at Escape, then to the board', async () => {
    await page.keyboard.press('/')
    await page.keyboard.type('maria')
    await row('maria 1').waitFor()
    await page.keyboard.press('Enter')
    await sheet('Order 1').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await chosen('maria 1')
    await page.locator('.w-find:focus').waitFor()
    await page.keyboard.press('ArrowDown')
    await chosen('maria 2')
    await page.keyboard.press('ArrowUp')
    await page.keyboard.press('ArrowUp')
    await page.keyboard.press('ArrowDown')
    await chosen('maria 1')
    await page.keyboard.press('ArrowDown')
    await page.keyboard.press('Enter')
    await sheet('Order 2').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await page.keyboard.press('Escape')
    await card('orders').waitFor()
    expect(await page.getByLabel('Search every spot').inputValue()).toBe('')
  })

  it('never shows what was found for an older text, and opens nothing before the answer', async () => {
    await page.keyboard.type('slow')
    await expect.poll(() => asked).toEqual(['slow'])
    await page.keyboard.press('Enter')
    await page.getByLabel('Search every spot').fill('maria')
    await row('maria 1').waitFor()
    await pause(800)
    expect(await row(/slow/).count()).toBe(0)
    expect(await page.locator('.w-sheet').count()).toBe(0)
  })

  it('finds a spot by its name, shows five rows until all are asked for, and says when there is nothing', async () => {
    await page.keyboard.type('n')
    await row('Notes').waitFor()
    expect([asked, await titles()]).toEqual([[], ['Refunds', 'Notes', 'Sign In']])
    expect(await page.locator('.w-result').evaluateAll((all) => (all as unknown as { offsetHeight: number }[]).map(({ offsetHeight }) => offsetHeight))).toEqual([64, 140, 64])
    await page.getByLabel('Search every spot').fill('many')
    await row('many 5').waitFor()
    expect(await row(/^many/).count()).toBe(5)
    await row('Show all 8').click()
    await row('many 8').waitFor()
    await page.getByLabel('Search every spot').fill('nobody')
    await page.getByText('Nothing found for “nobody”').waitFor()
  })

  it('runs an action of a found row and of a card from the menu of their keys', async () => {
    await page.keyboard.type('maria')
    await row('maria 1').waitFor()
    await page.keyboard.press('Control+k')
    await page.getByRole('menuitem', { name: 'Cancel it' }).waitFor()
    await page.keyboard.press('Enter')
    await expect.poll(() => cancelled).toEqual(['1'])
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await page.keyboard.press('Escape')
    await card('orders').waitFor()
    await page.keyboard.press('Control+k')
    await page.getByRole('menuitem', { name: 'Open' }).waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-find:focus').waitFor()
    await page.keyboard.press('Control+k')
    await page.getByRole('menuitem', { name: 'Clean up' }).click()
    await expect.poll(() => cancelled).toEqual(['1', undefined])
  })

  it('selects a button of the open sheet by its number for Return to press, but never while a person types', async () => {
    await page.keyboard.type('maria 2')
    await row('maria 2 1').waitFor()
    await page.keyboard.press('Enter')
    await page.keyboard.press('9')
    await sheet('Order 1').waitFor()
    expect(await page.getByLabel('Search every spot').inputValue()).toBe('maria 2')
    await page.keyboard.press('1')
    await page.keyboard.press('Enter')
    await sheet('Order 7').waitFor()
    await page.keyboard.press('2')
    await pause(100)
    expect(cancelled).toEqual([])
    await page.keyboard.press('Enter')
    await expect.poll(() => cancelled).toHaveLength(1)
    await expect.poll(() => asked).toEqual(['maria 2', 'maria 2'])
  })

  it('lists the keys, and leaves them at Escape', async () => {
    await page.keyboard.press('?')
    await page.getByRole('dialog', { name: 'Keys' }).waitFor()
    await page.keyboard.type('maria')
    await page.keyboard.press('Escape')
    await page.getByRole('dialog', { name: 'Keys' }).waitFor({ state: 'detached' })
    expect(asked).toEqual([])
  })
})
