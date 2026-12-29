import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Handlers } from '../../src/spots/spot.ts'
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
    show: ({ 'openspot.route': route }) => route
      ? ['frame=', 'class=gap-inner', '', 'field=loud', 'type=bool', 'title=Loud', 'value=false', '', 'field=name', 'title=Name', 'value=First', ''].join('\n')
      : [{ frame: '', title: 'Tasks' }, ...tasks.map((task) => ({ item: task, title: `Task ${task}`, action: task === '1' ? 'route push task/1 --title "Task one"' : 'finish' })), { button: 'trash', title: 'Trash' }],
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
    site.worker = server({ members: {}, roles: { anyone: { members: [], can: ['tasks'] } }, settings: {} }, { tasks: { handlers, inputs, settings: {}, bindings: {}, toml: TOML, title: 'Tasks' } })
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
    await page.getByRole('button', { name: 'Sign in', exact: true }).click()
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

  it('pushes a sheet and goes back', async () => {
    await page.getByRole('button', { name: 'Task 1', exact: true }).click()
    await page.getByRole('heading', { name: 'Task one' }).waitFor()
    await page.getByRole('button', { name: 'Back' }).click()
    await page.getByText('Task 9').waitFor()
  })

  it('waits before an action that confirms, and Undo stops it', async () => {
    await page.getByRole('button', { name: 'Actions of Task 3' }).click()
    await page.getByRole('menuitem', { name: 'Trash' }).click()
    await page.getByText('Trashing the task.').waitFor()
    await page.getByRole('button', { name: 'Undo' }).click()
    await page.getByText('Trashing the task.').waitFor({ state: 'detached' })
    expect(ran).toEqual([])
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
    await page.getByRole('button', { name: 'Actions', exact: true }).click()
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
