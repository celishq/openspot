import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Served } from '../../src/spots/spot.ts'
import { Site } from './site.ts'

type Box = { x: number; y: number; width: number; height: number }
/** The icon or the title at one moment: how much the sheet's shows, how much the card's shows, and how far apart they are. */
type Pair = { sheet: number; card: number; apart: number }
/** How a sheet and the face of its card lie at one moment: the sheet's box, how far apart their corners are, the parts of the header that both have, and how much shows of the close button, of what the sheet holds and of a face that a card draws itself. */
type Moment = { sheet: Box; gap: number; pairs: Pair[]; close: number; body: number; drawn: number }
/** Where the glass of the sheet that `at` holds or lies in is seen: where all its panes lie over each other. */
const GLASS = `window.glass = (at) => {
  const wrap = document.querySelector(at)?.closest('.w-glass')
  const boxes = [...(wrap?.querySelectorAll('.w-pane') ?? [])].map((pane) => pane.getBoundingClientRect())
  if (!boxes.length) return undefined
  const [x, y] = [Math.max(...boxes.map((box) => box.x)), Math.max(...boxes.map((box) => box.y))]
  return { x, y, width: Math.min(...boxes.map((box) => box.right)) - x, height: Math.min(...boxes.map((box) => box.bottom)) - y }
}`
type Seen = { boxes: Box[]; isOver: boolean }

const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))
const rows = Array.from({ length: 6 }, (_, at) => `item=${at}\ntitle=Row ${at}\naction=route push row\n`).join('\n')
let takes = 0
const chart = 'frame=\ntitle=Drawn\n\nnumber=n\nclass=card:flex\nvalue=12\n\n'
const spot = (title: string, size: 'small' | 'wide' | 'large' = 'wide', face = 'frame=\n\n'): Served => ({ title, handlers: { show: async ({ 'openspot.event': event, 'openspot.route': route }) => { if (route) return 'frame=\ntitle=Page\n\nitem=one\ntitle=One\n'; if (event === 'openspot.sheet.open') await pause(takes); return `${face}${event === 'openspot.sheet.open' || face !== chart ? rows : ''}` } }, inputs: {}, settings: {}, bindings: {}, toml: `title = "${title}"\n`, sizes: [size] })

/** Whether `numbers` only ever go one way, but for a rounding. */
const isOneWay = (numbers: number[]) => {
  const way = Math.sign((numbers.at(-1) ?? 0) - numbers[0])
  return numbers.every((each, at) => at === 0 || (each - numbers[at - 1]) * way >= -0.6)
}

describe.each([['Chromium', chromium], ['WebKit', webkit]] as const)('the motion in %s', (_, engine) => {
  const site = new Site()
  let browser: Browser
  let page: Page
  const boxOf = async (at: string) => (await page.locator(at).boundingBox()) as Box
  /** Steps each morph of a card and its sheet through 21 fixed moments as it begins, and notes how the two lie at each, however few frames this computer draws. */
  const stepMorphs = () => page.evaluate(() => {
    type Part = { getBoundingClientRect: () => Box; parentElement: Part | null }
    type Motion = { effect: { target: { closest: (at: string) => unknown }; getComputedTiming: () => { endTime: number } }; currentTime: number; pause: () => void; play: () => void }
    const { document, getComputedStyle, MutationObserver, window } = globalThis as unknown as {
      document: { body: object; querySelector: (at: string) => Part | null; getAnimations: () => Motion[] }
      getComputedStyle: (part: Part) => { opacity: string }
      MutationObserver: new (run: (changes: { addedNodes: Iterable<{ className?: string }> }[]) => void) => { observe: (on: object, what: object) => void }
      window: { morphs: Moment[][]; glass: (at: string) => Box }
    }
    window.morphs = []
    const part = (at: string) => document.querySelector(at) as Part
    const shown = (of: Part | null): number => (of ? Number(getComputedStyle(of).opacity) * shown(of.parentElement) : 1)
    new MutationObserver((changes) => {
      if (!changes.some(({ addedNodes }) => [...addedNodes].some(({ className }) => className?.includes('w-ghost')))) return
      const motions = document.getAnimations().filter(({ effect }) => effect.target.closest('.w-glass, .w-ghost'))
      const end = Math.max(...motions.map(({ effect }) => effect.getComputedTiming().endTime))
      for (const motion of motions) motion.pause()
      window.morphs.push(Array.from({ length: 21 }, (_, at) => {
        for (const motion of motions) motion.currentTime = (end * at) / 20
        const [{ x, y, width, height }, face] = [window.glass('.w-sheet'), part('.w-ghost').getBoundingClientRect()]
        const pairs = [['.w-sheet .w-head > .f-glyph', '.w-ghost .f-glyph'], ['.w-sheet h1', '.w-ghost .f-title']].flatMap(([one, other]) => {
          const [own, its] = [part(one), part(other)]
          if (!own || !its) return []
          const [a, b] = [own.getBoundingClientRect(), its.getBoundingClientRect()]
          return [{ sheet: shown(own), card: shown(its), apart: Math.max(Math.abs(a.x - b.x), Math.abs(a.y + a.height / 2 - b.y - b.height / 2)) }]
        })
        return { sheet: { x, y, width, height }, gap: Math.max(Math.abs(x - face.x), Math.abs(y - face.y)), pairs, close: shown(part('.w-sheet [data-act="close-spot"]')), body: shown(part('.w-sheet .w-body')), drawn: part('.w-ghost .f-undrawn') ? 0 : shown(part('.w-ghost .f-card')) }
      }))
      for (const motion of motions) {
        motion.currentTime = 0
        motion.play()
      }
    }).observe(document.body, { childList: true })
  })

  /** Notes the box of what is `at` the selector in every frame until `stop`. */
  const record = (at: string) => page.evaluate((selector) => {
    const { document, requestAnimationFrame, window } = globalThis as unknown as { document: { querySelector: (at: string) => { getBoundingClientRect: () => Box } | null }; requestAnimationFrame: (run: () => void) => void; window: { seen: Seen; glass: (at: string) => Box | undefined } }
    window.seen = { boxes: [], isOver: false }
    const look = () => {
      const box = selector === '.w-sheet' ? window.glass(selector) : document.querySelector(selector)?.getBoundingClientRect()
      if (box) window.seen.boxes.push({ x: box.x, y: box.y, width: box.width, height: box.height })
      if (!window.seen.isOver) requestAnimationFrame(look)
    }
    look()
  }, at)
  const stop = () => page.evaluate(() => {
    const { seen } = globalThis as unknown as { seen: Seen }
    seen.isOver = true
    return seen.boxes
  })

  beforeAll(async () => {
    const served = { a: spot('Alpha'), b: spot('Beta', 'small'), c: spot('Gamma'), d: spot('Delta', 'large'), e: spot('Epsilon'), f: spot('Zeta', 'large', chart) }
    site.worker = server({ members: {}, roles: { anyone: { members: [], can: Object.keys(served) } }, settings: {} } as never, served)
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    takes = 0
    await page?.close()
    page = await browser.newPage({ viewport: { width: 900, height: 700 }, reducedMotion: 'no-preference' })
    page.setDefaultTimeout(5000)
    await page.addInitScript(GLASS)
    await page.goto(site.origin)
    await page.locator('[data-card="e"]').waitFor()
    await pause(300)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it.each([['wide', '[data-card="a"]'], ['small', '[data-card="b"]'], ['large', '[data-card="d"]'], ['last', '[data-card="e"]'], ['drawn', '[data-card="f"]'], ['found', '[data-key="spot:c"]']])('grows a sheet out of a %s card to the place of the search and back, with one icon and one title all the way', async (kind, at) => {
    const seek = await boxOf('.w-seek')
    if (kind === 'found') await page.locator('.w-find').fill('Gamma')
    await page.locator(at).waitFor()
    await pause(300)
    const card = await boxOf(at)
    const look = (of: string) => page.locator(of).evaluate((each) => {
      const { font, color, backgroundColor } = (globalThis as unknown as { getComputedStyle: (part: unknown) => Record<string, string> }).getComputedStyle(each)
      return [font, color, backgroundColor]
    })
    const title = kind === 'small' || kind === 'drawn' ? undefined : await look(`${at} .f-title`)
    const glyph = kind === 'small' || kind === 'drawn' ? undefined : await look(`${at} .f-glyph`)
    await stepMorphs()
    await page.locator(`${at} .w-face`).click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(400)
    const sheet = await boxOf('.w-sheet')
    expect([sheet.x, sheet.y, sheet.width]).toEqual([seek.x, seek.y, seek.width])
    expect(await page.locator('.w-seek').evaluate((each) => (globalThis as unknown as { getComputedStyle: (part: unknown) => { opacity: string } }).getComputedStyle(each).opacity)).toBe('0')
    if (title) expect([await look('.w-sheet h1'), await look('.w-sheet .w-head > .f-glyph')]).toEqual([title, glyph])
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    const morphs = await page.evaluate(() => (globalThis as unknown as { morphs: Moment[][] }).morphs)
    expect(morphs.map(({ length }) => length)).toEqual([21, 21])
    for (const { gap, pairs } of morphs.flat()) {
      expect(gap).toBeLessThan(1)
      expect(pairs.length).toBe({ small: 1, drawn: 0 }[kind] ?? 2)
      for (const { sheet: own, card: its, apart } of pairs) expect([apart < 1, 1 - (1 - own) * (1 - its) > 0.5]).toEqual([true, true])
    }
    for (const morph of morphs) {
      for (const side of ['x', 'y', 'width', 'height'] as const) expect([side, isOneWay(morph.map((each) => each.sheet[side]))]).toEqual([side, true])
    }
    const [opening, closing] = morphs
    for (const { close } of [opening[0], closing[20]]) expect(close).toBeLessThan(0.05)
    for (const { body, drawn } of kind === 'drawn' ? morphs.flat() : []) expect([Math.max(body, drawn) > 0.1, Math.min(body, drawn) < 0.15]).toEqual([true, true])
    for (const [seen, place] of [[opening[0], card], [opening[20], sheet], [closing[0], sheet], [closing[20], card]] as const) {
      for (const side of ['x', 'y', 'width', 'height'] as const) expect(Math.abs(seen.sheet[side] - place[side])).toBeLessThan(1)
    }
    expect(await page.locator('.w-ghost').count()).toBe(0)
  })

  it('opens a list that came late in one way, with what it holds at its own size', async () => {
    takes = 400
    await record('.w-sheet')
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(500)
    const seen = await stop()
    expect(isOneWay(seen.map(({ height }) => height))).toBe(true)
    expect((await boxOf('.w-sheet [data-key="row:0"]')).width).toBe(439 - 26)
  })

  it('turns a page into a bar beside the next one, and the bar back into the page', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(500)
    const first = await boxOf('.w-sheet')
    const turned = async (press: () => Promise<void>) => {
      await page.evaluate(() => {
        type Motion = { effect: { target: { closest: (at: string) => unknown }; getComputedTiming: () => { endTime: number } }; currentTime: number; pause: () => void; play: () => void }
        const { document, MutationObserver, window } = globalThis as unknown as { document: { body: object; querySelector: (at: string) => { getBoundingClientRect: () => Box }; getAnimations: () => Motion[] }; MutationObserver: new (run: () => void) => { observe: (on: object, what: object) => void; disconnect: () => void }; window: { turn: [Box, Box][]; glass: (at: string) => Box } }
        const watch = new MutationObserver(() => {
          if (!document.querySelector('.w-leaving')) return
          watch.disconnect()
          const motions = document.getAnimations().filter(({ effect }) => effect.target.closest('.w-flow, .w-leaving'))
          const end = Math.max(...motions.map(({ effect }) => effect.getComputedTiming().endTime))
          for (const motion of motions) motion.pause()
          window.turn = Array.from({ length: 21 }, (_, at) => {
            for (const motion of motions) motion.currentTime = (end * at) / 20
            return ['#page .w-sheet', '.w-leaving'].map(window.glass) as [Box, Box]
          })
          for (const motion of motions) { motion.currentTime = 0; motion.play() }
        })
        delete (window as { turn?: unknown }).turn
        watch.observe(document.body, { childList: true })
      })
      await press()
      await page.waitForFunction(() => (globalThis as unknown as { turn?: unknown }).turn)
      await page.locator('.w-leaving').waitFor({ state: 'detached' })
      return page.evaluate(() => (globalThis as unknown as { turn: [Box, Box][] }).turn)
    }
    const near = (one: Box, other: Box) => { for (const side of ['x', 'y', 'width', 'height'] as const) expect([side, Math.abs(one[side] - other[side]) < 1]).toEqual([side, true]) }
    const onward = await turned(() => page.locator('.w-sheet [data-press="0"]').click())
    await pause(400)
    const [next, bar] = [await boxOf('.w-sheet'), await boxOf('.w-edge i')]
    near(onward[0][0], { x: first.x + first.width + 8, y: first.y + 26, width: 8, height: first.height - 52 })
    near(onward[0][1], first)
    near(onward[20][0], next)
    near(onward[20][1], bar)
    const back = await turned(() => page.locator('.w-edge').click())
    await pause(400)
    near(back[0][0], bar)
    near(back[20][0], first)
    near(back[20][1], await boxOf('.w-edge i'))
    for (const moments of [onward, back]) {
      for (const part of [0, 1]) for (const side of ['x', 'width', 'height'] as const) expect([side, isOneWay(moments.map((each) => each[part][side]))]).toEqual([side, true])
    }
  })

  it('moves cards, sheets and pages by what the browser can draw without the page, on a curve that Safari takes', async () => {
    await page.evaluate(() => {
      type Steps = Record<string, unknown>[]
      const { Element, window } = globalThis as unknown as { Element: { prototype: { animate: (steps: Steps, time: { easing: string }) => object } }; window: { moved: string[]; curves: string[] } }
      const own = Element.prototype.animate
      Object.assign(window, { moved: [], curves: [] })
      Element.prototype.animate = function (steps, time) {
        window.moved.push(...Object.keys(steps[0]).filter((name) => name !== 'offset' && new Set(steps.map((step) => String(step[name]))).size > 1))
        window.curves.push(time.easing)
        return own.call(this, steps, time)
      }
    })
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.getByRole('heading', { name: 'Page' }).waitFor()
    await pause(300)
    await page.locator('.w-edge').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await pause(300)
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    const { moved, curves } = await page.evaluate(() => { const { moved, curves } = globalThis as unknown as { moved: string[]; curves: string[] }; return { moved, curves } })
    const COLOURS = ['backgroundColor', 'outlineColor']
    expect([...new Set(moved)].filter((name) => !COLOURS.includes(name)).sort()).toEqual(['opacity', 'transform', 'translate'])
    expect(curves.filter((curve) => curve.startsWith('linear('))).toEqual([])
  })

  it('keeps the rows of a page in their places while it turns, also when a new answer comes', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.getByRole('heading', { name: 'Page' }).waitFor()
    await pause(500)
    takes = 60
    const answer = page.waitForResponse((response) => response.request().method() === 'POST')
    await page.evaluate(() => {
      const { document, requestAnimationFrame, window } = globalThis as unknown as { document: { getAnimations: () => { effect: { target: { matches: (at: string) => boolean } } }[] }; requestAnimationFrame: (run: () => void) => void; window: { loose: number } }
      window.loose = 0
      const look = () => { window.loose += document.getAnimations().filter(({ effect }) => effect.target.matches('.w-sheet .f-row')).length; requestAnimationFrame(look) }
      look()
    })
    await page.locator('.w-edge').click()
    await answer
    await pause(500)
    expect(await page.evaluate(() => (globalThis as unknown as { loose: number }).loose)).toBe(0)
  })

  it('slides a dropped card from where it was let go straight to its place', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    const from = await boxOf('[data-card="a"]')
    const middle = { x: from.x + from.width / 2, y: from.y + from.height / 2 }
    await page.mouse.move(middle.x, middle.y)
    await page.mouse.down()
    await page.mouse.move(middle.x + 60, middle.y + 60)
    await page.mouse.move(middle.x + 100, middle.y + 105)
    const held = await boxOf('[data-card="a"]')
    await pause(500)
    const slot = await boxOf('.w-landing')
    await record('[data-card="a"]')
    await page.mouse.up()
    await pause(600)
    const seen = await stop()
    const far = seen.map(({ x, y }) => Math.hypot(x - slot.x, y - slot.y))
    expect(Math.abs(far[0] - Math.hypot(held.x - slot.x, held.y - slot.y))).toBeLessThan(1)
    expect([isOneWay(far), Math.round(far.at(-1) ?? 9)]).toEqual([true, 0])
  })
})
