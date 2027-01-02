import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers } from '../../src/spots/spot.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

const TOML = 'title = "Tasks"\n[actions.finish]\nclose = false\n[actions.trash]\ntitle = "Trash"\nconfirm = "Trashing the task."\ndestructive = true\n[actions.loud]\n[actions.slow]\ntitle = "Slow"\n[actions.name]\n'

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('a sheet in %s', (_, type) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  let ran: string[]
  let tasks: string[]
  let release: (() => void) | undefined

  const handlers: Handlers = {
    show: ({ 'openspot.route': route }) => route === 'ask'
      ? [{ frame: '', title: 'Ask', class: 'gap-inner' }, { text: 'why', value: 'Why' }, { box: 'answers', class: 'flex-row gap-inner' }, { button: 'no', parent: 'answers', title: 'No', class: 'grow', action: 'finish' }, { button: 'maybe', parent: 'answers', title: 'Maybe', class: 'grow', action: 'finish' }, { button: 'yes', parent: 'answers', title: 'Yes', class: 'grow bg-accent', action: 'finish' }, { button: 'later', title: 'Later', class: 'grow', action: 'route push task/1 --title "Task one"' }]
      : route
      ? ['frame=', 'class=gap-inner', '', 'field=loud', 'type=bool', 'title=Loud', 'value=false', '', 'field=name', 'title=Name', 'value=First', ''].join('\n')
      : [{ frame: '', title: 'Tasks' }, ...tasks.map((task) => ({ item: task, title: `Task ${task}`, action: task === '1' ? 'route push task/1 --title "Task one"' : 'finish' })), { item: 'ask', title: 'Ask', action: 'route push ask --title "Ask"' }, { button: 'trash', title: 'Trash' }],
    finish: ({ 'openspot.item': item }) => {
      ran.push(`finish ${item}`)
      tasks = tasks.filter((task) => task !== item)
    },
    trash: ({ 'openspot.item': item }) => void ran.push(`trash ${item}`),
    loud: () => {
      throw new Error('The room is quiet.')
    },
    name: ({ 'openspot.value': value }) => void ran.push(`name ${value}`),
    slow: () => new Promise<void>((resolve) => {
      ran.push('slow')
      release = resolve
    }),
  }

  beforeAll(async () => {
    const inputs = Object.fromEntries(Object.keys(handlers).filter((word) => word !== 'show').map((word) => [word, {}]))
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: ['tasks'] } }, settings: {} }, served: { tasks: { handlers, inputs, settings: {}, bindings: {}, toml: TOML, title: 'Tasks' } } })
    await site.open()
    browser = await type.launch()
  })
  beforeEach(async () => {
    ran = []
    tasks = ['1', '2', '3', '4', '5', '6', '7', '8', '9']
    await page?.close()
    page = await browser.newPage({ viewport: { width: 1000, height: 700 } })
    page.setDefaultTimeout(10_000)
    await page.goto(`${site.origin}/#/tasks`)
    await page.getByText('Task 9').waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it('leaves the open spots for the door when a visitor signs in, and offers a new passkey there', async () => {
    await page.getByRole('button', { name: 'Close' }).click()
    const seek = await page.locator('.w-seek').boundingBox()
    await page.getByRole('button', { name: 'Sign in', exact: true }).click()
    const door = await page.locator('.w-door .w-about').boundingBox()
    expect([door?.x, door?.y, door?.width]).toEqual([seek?.x, seek?.y, seek?.width])
    await page.getByRole('button', { name: 'Sign in with a passkey' }).waitFor()
    expect([await page.getByText('Task 9').count(), new URL(page.url()).hash]).toEqual([0, ''])
    await page.getByRole('button', { name: "I'm new here" }).click()
    await page.getByLabel('Your name').waitFor()
  })

  it('runs an item, and shows the list that is left', async () => {
    await page.getByRole('button', { name: 'Task 2', exact: true }).click()
    await page.getByText('Task 2').waitFor({ state: 'detached' })
    expect(ran).toEqual(['finish 2'])
  })

  it('finds the items that a search names, and keeps the caret in it', async () => {
    await page.locator('.w-sheet').getByRole('searchbox').pressSequentially('task 4')
    await page.getByText('Task 3').waitFor({ state: 'detached' })
    expect(await page.locator('.w-row').count()).toBe(1)
    expect(await page.locator('.w-sheet').getByRole('searchbox').inputValue()).toBe('task 4')
  })

  it('shows what a search leaves, and all of it again, with no motion', async () => {
    await page.emulateMedia({ reducedMotion: 'no-preference' })
    await rested(page)
    await page.evaluate(() => {
      const { Element, window } = globalThis as unknown as { Element: { prototype: { animate: (...given: unknown[]) => object } }; window: { moves: number } }
      const own = Element.prototype.animate
      window.moves = 0
      Element.prototype.animate = function (...given) { window.moves++; return own.apply(this, given) }
    })
    const search = page.locator('.w-sheet').getByRole('searchbox')
    await search.fill('task 4')
    await page.getByText('Task 3').waitFor({ state: 'detached' })
    await search.fill('')
    await page.getByText('Task 3').waitFor()
    expect(await page.evaluate(() => (globalThis as unknown as { moves: number }).moves)).toBe(0)
  })

  const chosen = () => page.evaluate(() => (globalThis as unknown as { document: { activeElement: { textContent: string } } }).document.activeElement.textContent)
  const heading = (name: string) => page.getByRole('heading', { name, exact: true }).waitFor()

  it('pushes a sheet, leaves a bar for the one before it, and goes back and forward by the bars and the keys', async () => {
    await rested(page)
    const root = await page.locator('.w-sheet').boundingBox()
    await page.getByRole('button', { name: 'Task 1', exact: true }).click()
    await heading('Task one')
    await rested(page)
    const [sheet, bar] = [await page.locator('.w-sheet').boundingBox(), await page.locator('.w-edge i').boundingBox()]
    if (!root || !sheet || !bar) throw new Error('Nothing is drawn.')
    expect([sheet.x, sheet.y, sheet.width]).toEqual([root.x, root.y, root.width])
    expect([sheet.x - bar.x - bar.width, bar.width, bar.y - sheet.y, sheet.height - bar.height]).toEqual([8, 8, 26, 52])
    expect(await page.locator('.w-sheet-copy').count()).toBe(0)
    await page.getByRole('button', { name: 'Back to Tasks' }).click()
    await heading('Tasks')
    await page.getByRole('button', { name: 'Forward to Task one' }).click()
    await heading('Task one')
    await page.keyboard.press('ControlOrMeta+[')
    await heading('Tasks')
    await page.keyboard.press('ControlOrMeta+]')
    await heading('Task one')
    await page.keyboard.press('Escape')
    await heading('Tasks')
    expect(await page.locator('.w-edge').count()).toBe(0)
  })

  it('goes back by a button of its header on a phone', async () => {
    await page.setViewportSize({ width: 390, height: 800 })
    await page.getByRole('button', { name: 'Task 1', exact: true }).click()
    await heading('Task one')
    expect(await page.locator('.w-edge').count()).toBe(0)
    await page.getByRole('button', { name: 'Back to Tasks' }).click()
    await heading('Tasks')
  })

  it('selects a button with the arrows as it lies, and presses none until Return', async () => {
    await page.getByRole('button', { name: 'Ask', exact: true }).click()
    await heading('Ask')
    await expect.poll(chosen).toBe('No')
    for (const [key, is] of [['ArrowRight', 'Maybe'], ['ArrowRight', 'Yes'], ['ArrowRight', 'Yes'], ['ArrowLeft', 'Maybe'], ['ArrowDown', 'Later'], ['ArrowUp', 'No'], ['3', 'Yes']]) {
      await page.keyboard.press(key)
      expect([key, await chosen()]).toEqual([key, is])
    }
    expect(ran).toEqual([])
    await page.keyboard.press('Enter')
    await expect.poll(() => ran.length).toBe(1)
  })

  it('selects the first row of a list, and the row that a person comes back to', async () => {
    await expect.poll(chosen).toContain('Task 1')
    for (const _ of tasks) await page.keyboard.press('ArrowDown')
    expect(await chosen()).toContain('Ask')
    await page.keyboard.press('Enter')
    await heading('Ask')
    await page.keyboard.press('Escape')
    await heading('Tasks')
    await expect.poll(chosen).toContain('Ask')
  })

  it('goes round from the last line of a list to its first row and back, but not while the key is held', async () => {
    await expect.poll(chosen).toContain('Task 1')
    await page.keyboard.press('ArrowUp')
    await page.locator('.w-search:focus').waitFor()
    await page.keyboard.press('ArrowUp')
    await expect.poll(chosen).toContain('Ask')
    await page.keyboard.press('ArrowDown')
    await expect.poll(chosen).toContain('Task 1')
    await page.keyboard.down('ArrowDown')
    for (let at = 0; at < 20; at++) await page.keyboard.down('ArrowDown')
    await page.keyboard.up('ArrowDown')
    expect(await chosen()).toContain('Ask')
  })

  it('searches the list when a person types over it', async () => {
    await page.keyboard.type('task 4')
    await page.getByText('Task 3').waitFor({ state: 'detached' })
    expect(await page.locator('.w-sheet').getByRole('searchbox').inputValue()).toBe('task 4')
  })

  it('never scrolls sideways', async () => {
    await page.getByRole('button', { name: 'Ask', exact: true }).click()
    await heading('Ask')
    await rested(page)
    const wide = () => page.locator('.w-body').evaluate((body) => { const { scrollWidth, clientWidth } = body as unknown as { scrollWidth: number; clientWidth: number }; return scrollWidth - clientWidth })
    expect(await wide()).toBe(0)
  })

  it('waits before an action that confirms, and Undo stops it', async () => {
    await page.getByRole('button', { name: 'Task 3', exact: true }).click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Trash' }).click()
    await page.getByText('Trashing the task.').waitFor()
    await page.getByRole('button', { name: 'Undo' }).click()
    await page.getByText('Trashing the task.').waitFor({ state: 'detached' })
    expect(ran).toEqual([])
  })

  it('undoes what waits with Control and Z, also while the search has the focus', async () => {
    await page.getByRole('button', { name: 'Task 3', exact: true }).click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Trash' }).click()
    await page.getByText('Trashing the task.').waitFor()
    await page.locator('.w-search').focus()
    await page.keyboard.press('Control+z')
    await page.getByText('Trashing the task.').waitFor({ state: 'detached' })
    expect(ran).toEqual([])
  })

  it('shows the actions of a row when a finger rests on it, and does not press the row', async () => {
    const row = page.getByRole('button', { name: 'Task 3', exact: true })
    const { x, y } = (await row.boundingBox()) as { x: number; y: number }
    const at = { pointerType: 'touch', isPrimary: true, clientX: x + 30, clientY: y + 20, bubbles: true }
    await row.dispatchEvent('pointerdown', at)
    await page.getByRole('menuitem', { name: 'Trash' }).waitFor()
    await row.dispatchEvent('pointerup', at)
    await row.dispatchEvent('click')
    expect(await page.getByRole('menuitem', { name: 'Trash' }).count()).toBe(1)
    expect(await page.locator('.w-sheet h1').textContent()).not.toBe('Task 3')
  })

  it('gives a switch back its value when the change is refused, and keeps what is typed in a field', async () => {
    await page.getByRole('button', { name: 'Task 1', exact: true }).click()
    await page.getByRole('switch').click()
    await page.getByRole('alert').getByText('The room is quiet.').waitFor()
    expect(await page.getByRole('switch').isChecked()).toBe(false)
    await page.getByLabel('Name').fill('Second')
    await expect.poll(() => ran).toEqual(['name Second'])
    expect(await page.getByLabel('Name').inputValue()).toBe('Second')
  })

  it('ignores a second press while an action runs', async () => {
    await page.locator('.w-head').click({ button: 'right' })
    await page.getByRole('menuitem', { name: 'Slow' }).click()
    await page.getByRole('status').getByText('Working…').waitFor()
    await page.getByRole('button', { name: 'Task 2', exact: true }).click()
    release?.()
    await page.getByText('Working…').waitFor({ state: 'detached' })
    expect(ran).toEqual(['slow'])
  })

  it('moves among the rows by the arrow keys, and goes back to the board on a phone', async () => {
    await page.getByRole('button', { name: 'Task 2', exact: true }).focus()
    await page.keyboard.press('ArrowDown')
    expect(await page.evaluate(() => (globalThis as unknown as { document: { activeElement: { textContent: string } } }).document.activeElement.textContent)).toContain('Task 3')
    await page.setViewportSize({ width: 390, height: 800 })
    await page.getByRole('button', { name: 'Close' }).click()
    await page.getByText('Task 3').waitFor({ state: 'detached' })
    await page.locator('[data-card="tasks"]').waitFor()
  })
})
