import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { server } from '../../src/server.ts'
import type { Served } from '../../src/spots/spot.ts'
import { type Box, FILM, type Film } from './film.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

/** The icon or the title at one moment: how much the sheet's shows, how much the card's shows, and how far apart they are. */
type Pair = { sheet: number; card: number; apart: number }
/** How a sheet and the face of its card lie at one moment: the sheet's box, how far apart their corners are, the parts of the header that both have, and how much shows of the close button, of what the sheet holds and of a face that a card draws itself. */
type Moment = { sheet: Box; gap: number; pairs: Pair[]; close: number; body: number; drawn: number }
type Seen = { boxes: Box[]; isOver: boolean }

/** The 21 even moments of a motion, from its start to its end. */
const MOMENTS = Array.from({ length: 21 }, (_, at) => at / 20)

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
  const stepMorphs = () => page.evaluate((moments) => {
    type Part = { getBoundingClientRect: () => Box; parentElement: Part | null }
    const { document, getComputedStyle, MutationObserver, window } = globalThis as unknown as {
      document: { body: object; querySelector: (at: string) => Part | null }
      getComputedStyle: (part: Part) => { opacity: string }
      MutationObserver: new (run: (changes: { addedNodes: Iterable<{ className?: string }> }[]) => void) => { observe: (on: object, what: object) => void }
      window: { morphs: Moment[][] } & Film
    }
    window.morphs = []
    const part = (at: string) => document.querySelector(at) as Part
    const shown = (of: Part | null): number => (of ? Number(getComputedStyle(of).opacity) * shown(of.parentElement) : 1)
    new MutationObserver((changes) => {
      if (!changes.some(({ addedNodes }) => [...addedNodes].some(({ className }) => className?.includes('w-card-copy')))) return
      window.morphs.push(window.film('.w-glass, .w-card-copy', moments, () => {
        const [{ x, y, width, height }, face] = [window.glass('.w-sheet') as Box, part('.w-card-copy').getBoundingClientRect()]
        const pairs = [['.w-sheet .w-head > .f-glyph', '.w-card-copy .f-glyph'], ['.w-sheet h1', '.w-card-copy .f-title']].flatMap(([one, other]) => {
          const [own, its] = [part(one), part(other)]
          if (!own || !its) return []
          const [a, b] = [own.getBoundingClientRect(), its.getBoundingClientRect()]
          return [{ sheet: shown(own), card: shown(its), apart: Math.max(Math.abs(a.x - b.x), Math.abs(a.y + a.height / 2 - b.y - b.height / 2)) }]
        })
        return { sheet: { x, y, width, height }, gap: Math.max(Math.abs(x - face.x), Math.abs(y - face.y)), pairs, close: shown(part('.w-sheet [data-act="close-spot"]')), body: shown(part('.w-sheet .w-body')), drawn: part('.w-card-copy .f-undrawn') ? 0 : shown(part('.w-card-copy .f-card')) }
      }))
    }).observe(document.body, { childList: true })
  }, MOMENTS)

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
    site.worker = server({ config: { members: {}, roles: { anyone: { members: [], can: Object.keys(served) } }, settings: {} } as never, served })
    await site.open()
    browser = await engine.launch()
  })
  beforeEach(async () => {
    takes = 0
    await page?.close()
    page = await browser.newPage({ viewport: { width: 900, height: 700 }, reducedMotion: 'no-preference' })
    page.setDefaultTimeout(5000)
    await page.addInitScript(FILM)
    await page.goto(site.origin)
    await page.locator('[data-card="e"]').waitFor()
    await rested(page)
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
  })

  it.each([['wide', '[data-card="a"]'], ['small', '[data-card="b"]'], ['large', '[data-card="d"]'], ['last', '[data-card="e"]'], ['drawn', '[data-card="f"]'], ['found', '[data-key="spot:c"]']])('grows a sheet out of a %s card to the place of the search and back, with one icon and one title all the way', async (kind, at) => {
    const seek = await boxOf('.w-seek')
    if (kind === 'found') await page.locator('.w-find').fill('Gamma')
    await page.locator(at).waitFor()
    await rested(page)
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
    await rested(page)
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
    expect(await page.locator('.w-card-copy').count()).toBe(0)
  })

  it('opens a list that came late in one way, with what it holds at its own size', async () => {
    takes = 400
    await record('.w-sheet')
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    const seen = await stop()
    expect(isOneWay(seen.map(({ height }) => height))).toBe(true)
    expect((await boxOf('.w-sheet [data-key="row:0"]')).width).toBe(439 - 26)
  })

  it('turns a sheet into a bar beside the next one, and the bar back into the sheet', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    const first = await boxOf('.w-sheet')
    const turned = async (press: () => Promise<void>) => {
      await page.evaluate((moments) => {
        const { document, MutationObserver, window } = globalThis as unknown as { document: { body: object; querySelector: (at: string) => object | null }; MutationObserver: new (run: () => void) => { observe: (on: object, what: object) => void; disconnect: () => void }; window: { turn?: [Box, Box][] } & Film }
        const watch = new MutationObserver(() => {
          if (!document.querySelector('.w-sheet-copy')) return
          watch.disconnect()
          window.turn = window.film('.w-flow, .w-sheet-copy', moments, () => ['#page .w-sheet', '.w-sheet-copy'].map(window.glass) as [Box, Box])
        })
        delete window.turn
        watch.observe(document.body, { childList: true })
      }, MOMENTS)
      await press()
      await page.waitForFunction(() => (globalThis as unknown as { turn?: unknown }).turn)
      await page.locator('.w-sheet-copy').waitFor({ state: 'detached' })
      return page.evaluate(() => (globalThis as unknown as { turn: [Box, Box][] }).turn)
    }
    const near = (one: Box, other: Box) => { for (const side of ['x', 'y', 'width', 'height'] as const) expect([side, Math.abs(one[side] - other[side]) < 1]).toEqual([side, true]) }
    const onward = await turned(() => page.locator('.w-sheet [data-press="0"]').click())
    await rested(page)
    const [next, bar] = [await boxOf('.w-sheet'), await boxOf('.w-edge i')]
    near(onward[0][0], { x: first.x + first.width + 8, y: first.y + 26, width: 8, height: first.height - 52 })
    near(onward[0][1], first)
    near(onward[20][0], next)
    near(onward[20][1], bar)
    const back = await turned(() => page.locator('.w-edge').click())
    await rested(page)
    near(back[0][0], bar)
    near(back[20][0], first)
    near(back[20][1], await boxOf('.w-edge i'))
    for (const moments of [onward, back]) {
      for (const part of [0, 1]) for (const side of ['x', 'width', 'height'] as const) expect([side, isOneWay(moments.map((each) => each[part][side]))]).toEqual([side, true])
    }
  })

  it('moves cards and sheets by what needs no new layout, on a curve that Safari takes', async () => {
    await page.evaluate(() => {
      type Steps = Record<string, unknown>[]
      const { Element, window } = globalThis as unknown as { Element: { prototype: { animate: (steps: Steps, time: { easing: string }) => object } }; window: { moved: string[]; curves: string[]; loose: string[] } }
      const own = Element.prototype.animate
      Object.assign(window, { moved: [], curves: [], loose: [] })
      Element.prototype.animate = function (steps, time) {
        window.moved.push(...Object.keys(steps[0]).filter((name) => name !== 'offset' && new Set(steps.map((step) => String(step[name]))).size > 1))
        window.curves.push(time.easing)
        if (steps.length > 2 && time.easing !== 'linear') window.loose.push(JSON.stringify(steps[0]))
        return own.call(this, steps, time)
      }
    })
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.getByRole('heading', { name: 'Page' }).waitFor()
    await rested(page)
    await page.locator('.w-edge').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    const { moved, curves, loose } = await page.evaluate(() => { const { moved, curves, loose } = globalThis as unknown as Record<'moved' | 'curves' | 'loose', string[]>; return { moved, curves, loose } })
    const PAINTED = ['backgroundColor', 'borderRadius']
    expect([...new Set(moved)].filter((name) => !PAINTED.includes(name)).sort()).toEqual(['opacity', 'transform', 'translate'])
    expect(curves.filter((curve) => curve.startsWith('linear('))).toEqual([])
    expect(loose).toEqual([])
  })

  /** Presses `key` once a motion of the sheet is `least` of the way, and gives how far what is seen of `from` before it is from what is seen of `to` right after, less what it may go in the time between, which WebKit's clock counts. */
  const pressMidway = (key: string, from: string, to: string, least = 0.5) => page.evaluate(async ([name, before, after, share]) => {
    type Motion = { effect: { target: { closest: (at: string) => unknown }; getComputedTiming: () => { progress: number | null } } }
    const { document, dispatchEvent, KeyboardEvent, requestAnimationFrame, window } = globalThis as unknown as { document: { getAnimations: () => Motion[] }; dispatchEvent: (event: object) => void; KeyboardEvent: new (type: string, init: object) => object; requestAnimationFrame: (run: () => void) => void; window: { glass: (at: string) => Box | undefined } }
    const progress = () => document.getAnimations().find(({ effect }) => effect.target.closest('.w-glass'))?.effect.getComputedTiming().progress ?? 0
    const asked = performance.now()
    while (progress() < share || progress() > 0.98 || !window.glass(before)) {
      if (performance.now() - asked > 8000) throw new Error(`No motion to press ${name} into.`)
      await new Promise<void>((resolve) => requestAnimationFrame(resolve))
    }
    const start = performance.now()
    const seen = window.glass(before) as Box
    dispatchEvent(new KeyboardEvent('keydown', { key: name, bubbles: true }))
    const now = window.glass(after) as Box
    const PER_MS = 4
    return Math.max(...(['x', 'y', 'width', 'height'] as const).map((side) => Math.abs(now[side] - seen[side]))) - PER_MS * (performance.now() - start)
  }, [key, from, to, least] as const)
  /** Makes the motions of the page slow enough to be pressed into on any computer. */
  const slow = () => page.evaluate(() => {
    const { Element } = globalThis as unknown as { Element: { prototype: { animate: (steps: object, time: { duration: number }) => object } } }
    const own = Element.prototype.animate
    Element.prototype.animate = function (steps, time) { return own.call(this, steps, { ...time, duration: time.duration * 12 }) }
  })

  it('keeps the blur behind a sheet inside its glass, also when the page is late with its size', async () => {
    await page.addStyleTag({ content: ':root { --w-blur: blur(20px); }' })
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    await slow()
    await page.keyboard.press('Escape')
    await page.locator('.w-card-copy').waitFor()
    const { filter, isHeld, onTime, late } = await page.evaluate((moments) => {
      type Part = { getBoundingClientRect: () => Box; matches: (at: string) => boolean; closest: (at: string) => Part }
      type Motion = { cancel: () => void; effect: { target: Part; getKeyframes: () => Record<string, unknown>[] } }
      const { document, getComputedStyle, window } = globalThis as unknown as { document: { getAnimations: () => Motion[]; querySelector: (at: string) => Part }; getComputedStyle: (part: Part) => Record<'backdropFilter' | 'overflow', string>; window: Film }
      const blur = document.querySelector('.w-blur')
      const apart = (sides: (keyof Box)[]) => window.film('.w-glass, .w-card-copy', moments, () => {
        const [box, glass] = [blur.getBoundingClientRect(), window.glass('.w-sheet') as Box]
        return Math.max(...sides.map((side) => Math.abs(box[side] - glass[side])))
      })
      const onTime = apart(['x', 'y', 'width', 'height'])
      for (const motion of document.getAnimations()) if (motion.effect.target === blur && 'width' in motion.effect.getKeyframes()[0]) motion.cancel()
      return { filter: getComputedStyle(blur).backdropFilter, isHeld: getComputedStyle(blur.closest('.w-pane')).overflow, onTime, late: apart(['x', 'y']) }
    }, MOMENTS)
    expect([filter, isHeld]).toEqual(['blur(20px)', 'clip'])
    expect(Math.max(...onTime, ...late)).toBeLessThan(1)
  })

  it('turns a sheet round where it is when a person presses Esc or Return on its way', async () => {
    await slow()
    await page.locator('[data-card="a"].w-chosen').waitFor()
    await page.keyboard.press('Enter')
    expect(await pressMidway('Escape', '.w-sheet', '.w-sheet')).toBeLessThan(2)
    expect(await pressMidway('Enter', '.w-sheet', '.w-sheet', 0.02)).toBeLessThan(2)
    await page.locator('.w-card-copy').waitFor({ state: 'detached' })
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    expect(await page.locator('.w-over[inert], .w-has-spot .w-behind:not([inert])').count()).toBe(0)
    await page.keyboard.press('Escape')
    expect(await pressMidway('Enter', '.w-sheet', '.w-sheet')).toBeLessThan(2)
    expect(await pressMidway('Escape', '.w-sheet', '.w-sheet', 0.02)).toBeLessThan(2)
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    expect(await page.locator('.w-card-copy, .w-out').count()).toBe(0)
  })

  it('turns a sheet back from where it is when a person presses Esc on its way', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    const first = await boxOf('.w-sheet')
    await slow()
    await page.locator('.w-sheet [data-press="0"]').click()
    expect(await pressMidway('Escape', '.w-sheet-copy .w-sheet', '#page .w-sheet')).toBeLessThan(2)
    await page.locator('.w-sheet-copy').waitFor({ state: 'detached' })
    expect([await boxOf('.w-sheet'), await page.locator('.w-edge').count()]).toEqual([first, 0])
  })

  it('keeps both sheets until the end of a turn, also when an answer comes on the way', async () => {
    await page.setViewportSize({ width: 900, height: 260 })
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    const height = (await boxOf('.w-sheet')).height
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.getByRole('heading', { name: 'Page' }).waitFor()
    await rested(page)
    takes = 60
    await slow()
    const answer = page.waitForResponse((response) => response.request().method() === 'POST')
    await page.keyboard.press('Escape')
    await answer
    await pause(100)
    expect(await page.locator('.w-sheet-copy').count()).toBe(1)
    await page.locator('.w-sheet-copy').waitFor({ state: 'detached' })
    expect((await boxOf('.w-sheet')).height).toBe(height)
  })

  it('narrows a sheet into its bar as the app does: its words shrink with its height alone and fade with its width', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    await slow()
    const look = () => page.evaluate(() => {
      type Part = { getBoundingClientRect: () => Box; offsetWidth: number; offsetHeight: number }
      const { document, getComputedStyle, window } = globalThis as unknown as { document: { querySelector: (at: string) => Part }; getComputedStyle: (part: Part) => { opacity: string }; window: Film }
      return window.film('.w-glass, .w-flow', [0.05, 0.12, 0.2, 0.3, 0.5], () => ['#page', '.w-sheet-copy'].map((page) => {
        const [glass, sheet, head] = [window.glass(`${page} .w-sheet`) as Box, document.querySelector(`${page} .w-sheet`), document.querySelector(`${page} .w-sheet .w-head`)]
        return { width: glass.width, height: glass.height, zoom: head.getBoundingClientRect().height / head.offsetHeight, shown: Number(getComputedStyle(head).opacity), whole: Number(getComputedStyle(sheet).opacity) }
      }))
    })
    const FULL = (await boxOf('.w-sheet')).width
    const checked = async (heights: () => Promise<[number, number]>) => {
      const moments = await look()
      const own = await heights()
      for (const pages of moments) for (const [at, { width, height, zoom, shown }] of pages.entries()) {
        expect(zoom).toBeCloseTo(Math.min(height / own[at], 1), 1)
        expect(Math.abs(shown - Math.max((width / FULL - 0.3) / 0.7, 0))).toBeLessThan(0.06)
      }
      return moments
    }
    const list = (await boxOf('.w-sheet')).height
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.locator('.w-sheet-copy').waitFor()
    const natural = async (): Promise<number> => page.evaluate(() => Math.max(...[...(globalThis as unknown as { document: { querySelectorAll: (at: string) => Iterable<{ offsetHeight: number }> } }).document.querySelectorAll('#page .w-flow')].map(({ offsetHeight }) => offsetHeight)))
    const pushed = await checked(async () => [await natural(), list])
    expect(pushed.map(([, leaving]) => leaving.whole)).toEqual([1, 1, 1, 1, 1].map((_, at) => (at < 4 ? 1 : expect.any(Number))))
  })

  it('leaves the words of a card where they are when the sheet has gone back into it', async () => {
    await page.locator('.w-find').fill('Gamma')
    await page.locator('[data-key="spot:c"]').waitFor()
    await rested(page)
    await page.locator('[data-key="spot:c"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    await slow()
    await page.keyboard.press('Escape')
    await page.locator('.w-card-copy').waitFor()
    const apart = await page.evaluate(() => {
      const { document, window } = globalThis as unknown as { document: { querySelector: (at: string) => { getBoundingClientRect: () => Box } }; window: Film }
      return Math.max(...window.film('.w-glass, .w-card-copy', [1], () => ['.f-title', '.f-glyph'].flatMap((part) => {
        const [one, other] = [`#page .w-sheet .w-head ${part}`, `[data-key="spot:c"] ${part}`].map((at) => document.querySelector(at).getBoundingClientRect())
        return (['x', 'y', 'height'] as const).map((side) => Math.abs(one[side] - other[side]))
      }))[0])
    })
    expect(apart).toBeLessThan(0.05)
  })

  it('is as round as a small card, with a shadow of its size, when it has gone back into it', async () => {
    const small = page.locator('.w-card').filter({ has: page.locator('.w-face') })
    const radii = await small.evaluateAll((cards) => cards.map((card) => (globalThis as unknown as { getComputedStyle: (part: unknown) => { borderRadius: string } }).getComputedStyle((card as unknown as { querySelector: (at: string) => unknown }).querySelector('.w-face')).borderRadius))
    const at = radii.findIndex((radius) => radius !== '26px')
    expect(at).toBeGreaterThan(-1)
    const box = await small.nth(at).boundingBox()
    await small.nth(at).locator('.w-face').click()
    await page.locator('.w-sheet').waitFor()
    await rested(page)
    await slow()
    await page.keyboard.press('Escape')
    await page.locator('.w-card-copy').waitFor()
    const [rounds, shadow] = await page.evaluate(() => {
      type Part = { getBoundingClientRect: () => Box }
      const { document, getComputedStyle, window } = globalThis as unknown as { document: { querySelectorAll: (at: string) => Iterable<Part> }; getComputedStyle: (part: Part) => { borderRadius: string; opacity: string }; window: Film }
      return window.film('.w-glass, .w-card-copy', [1], () => {
        const rounds = [...document.querySelectorAll('.w-glass .w-pane, .w-glass .w-sheet')].map((part) => Math.round(Number.parseFloat(getComputedStyle(part).borderRadius)))
        const cast = [...document.querySelectorAll('.w-cast i')].find((part) => Number(getComputedStyle(part).opacity) > 0.99) as Part
        const { x, y, width, height } = cast.getBoundingClientRect()
        return [rounds, { x, y, width, height, radius: Math.round(Number.parseFloat(getComputedStyle(cast).borderRadius)) }] as const
      })[0]
    })
    expect(new Set(rounds)).toEqual(new Set([Math.round(Number.parseFloat(radii[at]))]))
    expect(shadow.radius).toBe(rounds[0])
    for (const side of ['x', 'y', 'width', 'height'] as const) expect(Math.abs(shadow[side] - (box as Box)[side])).toBeLessThan(0.5)
  })

  it('keeps one corner all the way out of a small card and back', async () => {
    await page.locator('.w-find').fill('')
    const card = page.locator('.w-card').filter({ has: page.locator('.w-face') }).first()
    const changing = () => page.evaluate(() => (globalThis as unknown as { document: { getAnimations: () => { effect: { getKeyframes: () => Record<string, unknown>[] } }[] } }).document.getAnimations()
      .filter(({ effect }) => { const [first, ...rest] = effect.getKeyframes(); return ['borderRadius', 'borderTopLeftRadius', 'width', 'height'].some((name) => rest.some((each) => each[name] !== first[name])) }).length)
    await slow()
    await card.locator('.w-face').click()
    await page.locator('.w-card-copy').waitFor()
    expect(await changing()).toBe(0)
  })

  it('rounds its light like its glass', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await rested(page)
    const radii = await page.locator('.w-glass').first().evaluate((glass) => {
      const { getComputedStyle } = globalThis as unknown as { getComputedStyle: (part: unknown) => { borderRadius: string } }
      return [...(glass as unknown as { querySelectorAll: (at: string) => Iterable<unknown> }).querySelectorAll('.w-sheet, .w-pane, .w-cast, .w-blur, .w-light, .w-light i, .w-ring')].map((part) => getComputedStyle(part).borderRadius)
    })
    expect(new Set(radii)).toEqual(new Set(['26px']))
  })

  it('has one light on its edge, as strong on the way as at rest', async () => {
    const light = () => page.locator('.w-glass').first().evaluate((glass) => {
      type Part = { children: Iterable<Part>; matches: (at: string) => boolean; closest: (at: string) => unknown }
      const { getComputedStyle } = globalThis as unknown as { getComputedStyle: (part: Part) => { boxShadow: string; opacity: string } }
      const all = (part: Part): Part[] => [part, ...[...part.children].flatMap(all)]
      const own = all(glass as unknown as Part)
      return [own.filter((part) => part.matches('.w-light')).map((part) => getComputedStyle(part).opacity), own.filter((part) => part.matches('.w-sheet, .w-ring, .w-pane') && getComputedStyle(part).boxShadow !== 'none').length]
    })
    await slow()
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-card-copy').waitFor()
    const onTheWay = await light()
    await page.locator('.w-card-copy').waitFor({ state: 'detached' })
    expect(onTheWay).toEqual(await light())
    expect(onTheWay[1]).toBe(0)
  })

  it('leaves a sheet that opens alone until it has opened, when an answer comes and when the page is drawn again', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await page.keyboard.press('Escape')
    await page.locator('.w-sheet').waitFor({ state: 'detached' })
    await rested(page)
    takes = 60
    await slow()
    await page.evaluate(() => {
      const { Animation, window } = globalThis as unknown as { Animation: { prototype: { cancel: () => void } }; window: { stopped: number } }
      const own = Animation.prototype.cancel
      window.stopped = 0
      Animation.prototype.cancel = function () { window.stopped++; own.call(this) }
    })
    const answer = page.waitForResponse((response) => (response.request().postData() ?? '').includes('openspot.sheet.open'))
    await page.keyboard.press('Enter')
    await answer
    await pause(200)
    await page.evaluate(() => { const { dispatchEvent, Event } = globalThis as unknown as { dispatchEvent: (event: object) => void; Event: new (type: string) => object }; dispatchEvent(new Event('resize')) })
    expect([await page.locator('.w-card-copy').count(), await page.evaluate(() => (globalThis as unknown as { stopped: number }).stopped)]).toEqual([1, 0])
    await page.locator('.w-card-copy').waitFor({ state: 'detached' })
  })

  it('keeps the rows of a sheet in their places while it turns, also when a new answer comes', async () => {
    await page.locator('[data-card="a"] .w-face').click()
    await page.locator('.w-sheet').getByText('Row 5').waitFor()
    await page.locator('.w-sheet [data-press="0"]').click()
    await page.getByRole('heading', { name: 'Page' }).waitFor()
    await rested(page)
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
    await rested(page)
    expect(await page.evaluate(() => (globalThis as unknown as { loose: number }).loose)).toBe(0)
  })

  it('slides a dropped card from where it was let go straight to its place', async () => {
    await page.getByRole('button', { name: 'Edit' }).click()
    await rested(page)
    const from = await boxOf('[data-card="a"]')
    const middle = { x: from.x + from.width / 2, y: from.y + from.height / 2 }
    await page.mouse.move(middle.x, middle.y)
    await page.mouse.down()
    await page.mouse.move(middle.x + 60, middle.y + 60)
    await page.mouse.move(middle.x + 100, middle.y + 105)
    const held = await boxOf('[data-card="a"]')
    await rested(page)
    const slot = await boxOf('.w-landing')
    await record('[data-card="a"]')
    await page.mouse.up()
    await rested(page)
    const seen = await stop()
    const far = seen.map(({ x, y }) => Math.hypot(x - slot.x, y - slot.y))
    expect(Math.abs(far[0] - Math.hypot(held.x - slot.x, held.y - slot.y))).toBeLessThan(1)
    expect([isOneWay(far), Math.round(far.at(-1) ?? 9)]).toEqual([true, 0])
  })
})
