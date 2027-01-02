import { readFileSync } from 'node:fs'
import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { Refusal } from '../../src/refusal.ts'
import { server } from '../../src/server.ts'
import type { Handlers } from '../../src/spots/spot.ts'
import { SpotToml } from '../../src/spots/spot-toml.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

/** What each row of keys selects in a list of four, as the Mac app reads it too. */
const SELECTIONS: { rows: string[]; cases: { keys: string[]; selects: string[] }[]; acts: { selects: string[]; on: string | null; leaves: string[] }[] } = JSON.parse(readFileSync(new URL('fixture/selections.json', import.meta.url), 'utf8'))
const KEYS: Record<string, string> = { return: 'Enter', down: 'ArrowDown', 'shift+down': 'Shift+ArrowDown', 'cmd+a': 'Control+a', escape: 'Escape' }

const TOML = `title = "Ads"
[actions.bid]
code = "BC"
close = false
inputs.value = { type = "number", required = true, pattern = '^[1-9]\\d*$' }
[actions.share]
code = "BC"
close = false
inputs.value = { type = "number", pattern = '^0?\\.\\d+$' }
[actions.stop]
code = "X"
close = false
[actions.plan]
code = "D"
close = false
inputs.days = { type = "number" }
inputs.sure = "bool"
[actions.confirm]
close = false
inputs.code = "text"
[actions.fail]
code = "F"
close = false
inputs.day = { type = "number" }
[actions.pick]
close = false
inputs.days = { type = "[choice]", options = ["mon", "tue"] }
`
const NAMED = ['Alpha', 'Beta', 'Gamma', 'Delta', 'Epsilon', 'Zeta', 'Eta', 'Theta', 'Iota', 'Kappa', 'Lambda', 'Sigma']
const NAMES = Array.from({ length: 14 }, (_, at) => `Metric ${at + 1}`)

describe.each([['chromium', chromium], ['webkit', webkit]] as const)('a list that takes a selection in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let ran: unknown[][]

  const handlers: Handlers = {
    show: () => [
      { box: 'ads', role: 'list', select: 'many', pin: 'code', 'column.name': 'Name', 'column.code': 'Code', ...Object.fromEntries(NAMES.map((title, at) => [`column.m${at}`, title])), numbers: NAMES.map((_, at) => `m${at}`), sort: '' },
      ...NAMED.map((name, id) => ({ item: `${id}`, parent: 'ads', title: name, hides: id === 3 ? ['stop'] : [], 'data.name': [name, 'Lamps'], 'data.code': `C${id}`, ...Object.fromEntries(NAMES.map((_, at) => [`data.m${at}`, [`$${at}.00`, '$0.00']])) })),
      { button: 'bid', title: 'Bid…', scope: 'item' },
      { button: 'share', title: 'Share…', scope: 'item' },
      { button: 'stop', title: 'Stop', scope: 'item' },
      { button: 'pick', title: 'Pick Days', scope: 'item' },
      { button: 'plan', title: 'Plan…', scope: 'item' },
      { button: 'fail', title: 'Fail…', scope: 'item' },
      { button: 'confirm', title: 'Confirm…', scope: 'item' },
    ],
    bid: (input) => void ran.push(['bid', input['openspot.items'], input.value]),
    share: (input) => void ran.push(['share', input['openspot.items'], input.value]),
    stop: (input) => void ran.push(['stop', input['openspot.items']]),
    plan: (input) => (input.sure === undefined ? [{ form: 'plan', title: 'Plan' }, { field: 'days', value: `${input.days}` }, { field: 'sure', type: 'switch', value: 'true' }, { button: 'plan', title: 'Save' }] : void ran.push(['plan', input['openspot.items'], input.days])),
    confirm: (input) => (input.code === undefined ? [{ form: 'confirm', title: 'Confirm' }, { field: 'changes', variant: 'multiline', readonly: true, value: 'Alpha\nBeta' }, { field: 'code', readonly: true, value: 'X' }, { button: 'confirm', title: 'Change 2' }] : void ran.push(['confirm', input['openspot.items'], input.code])),
    fail: () => { throw new Refusal('No such day') },
    pick: (input) => (input.days ? void ran.push(['pick', input.days]) : [{ form: 'pick', title: 'Pick' }, { field: 'days', type: '[choice]', look: 'list', required: true }, { option: 'mon', title: 'Monday', parent: 'days' }, { option: 'tue', title: 'Tuesday', parent: 'days' }, { button: 'pick', title: 'Save' }]),
  }
  const open = async (width = 1400) => {
    await page.setViewportSize({ width, height: 700 })
    await page.goto(`${site.origin}/#/ads`)
    await page.locator('.w-row').first().waitFor()
    await rested(page)
  }
  const selected = () => page.locator('.w-selected .w-press').evaluateAll((all) => all.map((each) => (each as unknown as { dataset: { press: string } }).dataset.press))
  const ask = () => page.getByRole('searchbox', { name: 'Search actions' })

  beforeAll(async () => {
    const { actions } = new SpotToml(TOML)
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['ads'] } }, settings: {} }, served: { ads: { handlers, inputs: Object.fromEntries(Object.entries(actions).map(([name, { inputs }]) => [name, inputs])), settings: {}, bindings: {}, databases: {}, toml: TOML, title: 'Ads' } } })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    ran = []
    await page?.close()
    page = await browser.newPage()
    page.setDefaultTimeout(5000)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('selects by Return, by Shift with an arrow and by a click, and Escape clears it before it closes the spot', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    expect(await selected()).toEqual(['0', '1'])
    await page.locator('.w-row').nth(2).click()
    await page.getByText('3 selected').waitFor()
    await page.keyboard.press('Enter')
    expect(await selected()).toEqual(['0', '1'])
    await page.keyboard.press('Control+a')
    expect(await selected()).toHaveLength(NAMED.length)
    await page.keyboard.press('Escape')
    expect(await selected()).toEqual([])
    expect(await page.locator('.w-sheet').count()).toBe(1)
  })

  it.each(SELECTIONS.cases)('selects $selects by $keys', async ({ keys, selects }) => {
    await open()
    await page.locator('.w-row').nth(SELECTIONS.rows.length).waitFor()
    for (const key of keys) {
      if (!key.startsWith('type:')) await page.keyboard.press(KEYS[key])
      else {
        const text = key.slice('type:'.length)
        await page.getByRole('searchbox', { name: 'Search', exact: true }).fill(text)
        await expect.poll(() => page.locator('.w-row').count()).toBe(text ? 1 : NAMED.length)
      }
    }
    await page.getByRole('searchbox', { name: 'Search', exact: true }).fill('')
    await expect.poll(() => page.locator('.w-row').count()).toBe(NAMED.length)
    const all = (await selected()).map((id) => NAMED[Number(id)])
    expect(all.filter((name) => SELECTIONS.rows.includes(name))).toEqual(selects)
  })

  it('keeps the selection while a person searches, and Return selects the first row found', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.type('gam')
    await page.getByText('Alpha').waitFor({ state: 'detached' })
    await page.keyboard.press('Enter')
    await page.getByText('2 selected').waitFor()
    await page.getByRole('searchbox', { name: 'Search', exact: true }).fill('')
    await page.getByText('Alpha').waitFor()
    expect(await selected()).toEqual(['0', '2'])
  })

  it('runs one action once for every selected row, with the number typed in the menu, then clears the selection', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    await page.keyboard.press('Control+k')
    await ask().waitFor()
    await page.keyboard.type('BC=75')
    expect(await page.getByRole('menuitem').allTextContents()).toEqual([expect.stringContaining('Bid 75')])
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['bid', ['0', '1'], 75]])
    await expect.poll(selected).toEqual([])
  })

  it('runs two typed codes in turn, the second once the form of the first is saved', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    await page.keyboard.press('Control+k')
    await ask().fill('D=2 BC=75')
    expect(await page.getByRole('menuitem').allTextContents()).toEqual(['Plan 2, Bid 75'])
    await page.keyboard.press('Enter')
    await page.getByRole('button', { name: 'Save' }).click()
    await expect.poll(() => ran).toEqual([['plan', ['0', '1'], 2], ['bid', ['0', '1'], 75]])
  })

  it('starts a form that only confirms on its button, and no arrow stops at a field that nobody can edit', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    await page.keyboard.press('Control+k')
    await ask().fill('confirm')
    await page.keyboard.press('Enter')
    const change = page.getByRole('button', { name: 'Change 2' })
    const isOn = () => change.evaluate((button) => button.matches(':focus'))
    await expect.poll(isOn).toBe(true)
    await page.locator('textarea').click()
    await page.keyboard.press('ArrowDown')
    await expect.poll(isOn).toBe(true)
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['confirm', ['0', '1'], 'X']])
  })

  it('asks for the one number of an action in the place of its search, and goes back to the list', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    await page.keyboard.press('Control+k')
    const number = () => page.getByRole('searchbox', { name: 'Bid' })
    const pick = async () => {
      await ask().fill('bid')
      await page.keyboard.press('Enter')
      await page.getByText('Type a number').waitFor()
      expect(await number().inputValue()).toBe('')
    }
    await pick()
    await page.keyboard.press('Backspace')
    await pick()
    await page.keyboard.type('0.5')
    await page.getByText('Bid doesn\'t take “0.5”').waitFor()
    await page.keyboard.press('Enter')
    expect(ran).toEqual([])
    await page.keyboard.press('Escape')
    await pick()
    await page.getByRole('button', { name: 'Back to the actions' }).click()
    await pick()
    await page.keyboard.type('75')
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['bid', ['0', '1'], 75]])
  })

  it('runs an action whose number is optional with none', async () => {
    await open()
    await page.keyboard.press('Control+k')
    await ask().fill('share')
    await page.keyboard.press('Enter')
    await page.getByRole('searchbox', { name: 'Share' }).waitFor()
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['share', ['0'], undefined]])
  })

  it('opens the form of an action that has more than a number', async () => {
    await open()
    await page.keyboard.press('Control+k')
    await ask().fill('plan')
    await page.keyboard.press('Enter')
    await page.getByRole('button', { name: 'Save' }).waitFor()
  })

  it('stops at a code that fails', async () => {
    await open()
    await page.keyboard.press('Control+k')
    await ask().fill('F=1 BC=75')
    await page.keyboard.press('Enter')
    await page.getByText('No such day').waitFor()
    expect(ran).toEqual([])
  })

  it.each(SELECTIONS.acts)('leaves $leaves selected of $selects once an action on $on is done', async ({ selects, on, leaves }) => {
    await open()
    const row = (name: string) => page.locator('.w-row').nth(NAMED.indexOf(name))
    for (const name of selects) await row(name).click({ modifiers: ['ControlOrMeta'] })
    if (on) await row(on).click({ button: 'right' })
    else await page.keyboard.press('Control+k')
    await ask().fill('x')
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['stop', (on && !selects.includes(on) ? [on] : selects).map((name) => String(NAMED.indexOf(name)))]])
    await expect.poll(async () => (await selected()).map((id) => NAMED[Number(id)])).toEqual(leaves)
  })

  it('offers only what every selected row does, and acts on the first row while a person searches', async () => {
    await open()
    await page.keyboard.press('Control+a')
    await page.keyboard.press('Control+k')
    await ask().waitFor()
    expect(await page.getByRole('menuitem', { name: 'Stop' }).count()).toBe(0)
    await page.keyboard.press('Escape')
    await page.keyboard.press('Escape')
    await page.keyboard.type('beta')
    await page.getByText('Alpha').waitFor({ state: 'detached' })
    await page.keyboard.press('Control+k')
    await ask().fill('x')
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['stop', ['1']]])
  })

  it('keeps every column, and its first and its pinned one in sight as it scrolls', async () => {
    await open(800)
    expect(await page.locator('.w-titles .w-cell').count()).toBe(16)
    const body = page.locator('.w-body')
    const edges = () => page.locator('.w-row').first().locator('.w-cell').evaluateAll((all) => [all[0], all[all.length - 1]].map((each) => Math.round((each as unknown as { getBoundingClientRect: () => { x: number } }).getBoundingClientRect().x)))
    const [first, last] = await edges()
    await body.evaluate((each) => { (each as unknown as { scrollLeft: number }).scrollLeft = 200 })
    const [then, end] = await edges()
    expect(Math.abs(then - first)).toBeLessThan(8)
    expect(end).toBe(last)
    const row = await page.locator('.w-row').first().boundingBox()
    const titles = await page.locator('.w-titles').boundingBox()
    expect(row?.width).toBe(titles?.width)
  })

  it('covers the rows with its titles as they scroll under them', async () => {
    await page.setViewportSize({ width: 900, height: 400 })
    await page.goto(`${site.origin}/#/ads`)
    await page.locator('.w-row').first().waitFor()
    await rested(page)
    const bare = await page.evaluate(`(() => {
      const body = document.querySelector('.w-body'), titles = document.querySelector('.w-titles'), bad = []
      for (let top = 0; top < 90; top += 7) {
        body.scrollTop = top
        const { x, y, width, height } = titles.getBoundingClientRect(), { left } = body.getBoundingClientRect()
        for (const at of [left + 20, left + 60]) for (let down = 6; down < height; down += 6) if (!titles.contains(document.elementFromPoint(at, y + down))) bad.push([top, at, down])
      }
      return bad
    })()`)
    expect(bare).toEqual([])
  })

  it('says its keys below the sheet, and how many rows are selected', async () => {
    await open()
    const hint = page.locator('.w-hints')
    expect(await hint.innerText()).toMatch(/Select more/)
    const [sheet, line] = await Promise.all([page.locator('.w-sheet').boundingBox(), hint.boundingBox()])
    expect(line?.y).toBeGreaterThanOrEqual((sheet?.y ?? 0) + (sheet?.height ?? 0))
    expect((line?.y ?? 0) + (line?.height ?? 0)).toBeLessThanOrEqual(700)
    await page.keyboard.press('Enter')
    await hint.getByText('1 selected').waitFor()
    await hint.getByText('Actions').click()
    await page.getByRole('menuitem', { name: 'Stop' }).click()
    await expect.poll(() => ran).toEqual([['stop', ['0']]])
  })

  it('opens its menu under the row, marks that row, and moves its ring with the pointer', async () => {
    await open()
    const row = page.locator('.w-row').first()
    await row.click({ button: 'right', position: { x: 200, y: 20 } })
    await ask().waitFor()
    const [of, menu] = await Promise.all([row.boundingBox(), page.locator('.w-menu').evaluate((each) => { const { offsetLeft, offsetTop } = each as unknown as { offsetLeft: number; offsetTop: number }; return { x: offsetLeft, y: offsetTop } })])
    expect(Math.round(menu.y - (of?.y ?? 0) - (of?.height ?? 0))).toBe(8)
    expect(Math.round(menu.x - (of?.x ?? 0))).toBe(200)
    expect(await page.locator('.w-marked').count()).toBe(1)
    await page.getByRole('menuitem', { name: 'Stop' }).hover()
    expect(await page.locator('.w-at').innerText()).toMatch(/^Stop/)
    await page.keyboard.press('Enter')
    await expect.poll(() => ran).toEqual([['stop', ['0']]])
  })

  it('acts on the row alone that a right click finds outside the selection, and on the selection from inside it', async () => {
    await open()
    await page.keyboard.press('Enter')
    await page.keyboard.press('Shift+ArrowDown')
    await page.locator('.w-row').nth(2).click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Stop' }).click()
    await expect.poll(() => ran).toEqual([['stop', ['2']]])
    await page.keyboard.press('Control+a')
    await page.keyboard.press('Escape')
    await page.locator('.w-row').nth(0).click()
    await page.locator('.w-row').nth(1).click()
    await page.locator('.w-row').nth(1).click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Stop' }).click()
    await expect.poll(() => ran.at(-1)).toEqual(['stop', ['0', '1']])
  })

  it('shows the words of its menu as soon as the menu, and has no menu for what only sorts', async () => {
    await open()
    await page.locator('.w-row').nth(2).click({ button: 'right' })
    const waits = await page.locator('.w-menu *').evaluateAll((all) => all.flatMap((part) => (part as unknown as { getAnimations: () => { effect: { getTiming: () => { delay: number } } }[] }).getAnimations().map(({ effect }) => effect.getTiming().delay)))
    expect(waits).toEqual([])
    await page.keyboard.press('Escape')
    await page.locator('.w-head').click({ button: 'right' })
    expect(await page.locator('.w-menu').count()).toBe(0)
  })

  it('takes one of several choices where a field needs any', async () => {
    await open()
    await page.locator('.w-row').first().click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Pick Days' }).click()
    await page.getByText('Tuesday').click()
    const colours = await page.locator('.w-option').evaluateAll((all) => all.map((each) => (globalThis as unknown as { getComputedStyle: (of: unknown) => { backgroundColor: string } }).getComputedStyle(each).backgroundColor))
    expect(colours[0]).not.toBe(colours[1])
    await page.getByRole('button', { name: 'Save' }).click()
    await expect.poll(() => ran).toEqual([['pick', ['tue']]])
  })
})
