import { Frame } from '../src/frame/frame.ts'
import { type Size, SIZES, card, glyphCard } from '../src/frame/html/card.ts'
import { form, sheet } from '../src/frame/html/sheet.ts'
import { icon } from '../src/frame/html/words.ts'
import { frameOf } from '../src/frame/lines.ts'
import { readFrame } from '../src/frame/tree.ts'
import { type Call, TEAM } from './team.ts'

const CARDS: [id: string, size: Size, blocks?: Record<string, unknown>[]][] = [
  ['refunds', 'strip'],
  ['orders', 'large', [{ frame: '', class: 'gap-inner' }, { number: 'orders', variant: 'series', title: 'Orders today', class: 'card:flex grow', value: [3, 5, 4, 8, 6, 9, 12, 7, 10, 14, 11, 12] }]],
  ['status', 'square', [{ frame: '' }, { number: 'up', variant: 'ring', title: 'Status', value: 98, max: 100, unit: '%', class: 'card:flex grow h-full' }]],
  ['on-call', 'wide'], ['deploys', 'wide'], ['access', 'small'], ['flags', 'small'], ['invoices', 'small'], ['runbooks', 'small'],
]

const CALLS: Record<string, { call: Call; title: string; isBack?: boolean }> = {
  list: { call: { word: 'show', route: '', inputs: {} }, title: 'Refunds' },
  form: { call: { word: 'refund', route: '', inputs: {} }, title: 'Refund an order', isBack: true },
  approval: { call: { word: 'show', route: 'job/r1', inputs: {} }, title: 'Refund of $80', isBack: true },
}

const HINTS: Record<string, [string, string][]> = { home: [['↩', 'Open']], list: [['↩', 'Open'], ['Esc', 'Close']], form: [['⌘↩', 'Refund'], ['Esc', 'Back']], approval: [['⌘↩', 'Approve'], ['⌫', 'Reject'], ['Esc', 'Back']] }

const disc = (name: string) => `<span class="l-disc">${icon(name)}</span>`
const hints = (state: string) => `<div class="f-surface l-hints">${HINTS[state].map(([key, does]) => `<span><kbd>${key}</kbd>${does}</span>`).join('')}</div>`

function cards(): string {
  const drawn = CARDS.map(([id, size, blocks]) => {
    const { title, icon: glyph, detail = '' } = TEAM[id]
    const [columns, rows] = SIZES[size]
    const face = blocks ? card(readFrame(frameOf(blocks)), size) : glyphCard({ icon: glyph, title, detail }, size)
    return `<div style="grid-column:span ${columns};grid-row:span ${rows}" title="${title}">${face}</div>`
  })
  return `<div class="l-cards">${drawn.join('')}</div>`
}

const search = (isOn = false) => `<div class="f-surface l-search${isOn ? ' l-on' : ''}">${icon('magnifyingglass')}<span class="f-secondary">Search spots</span></div>`
const panel = (isOn: boolean) => `<div class="l-panel">${search(isOn)}${cards()}</div>`

function opened(state: string): string {
  const { call, title, isBack } = CALLS[state]
  const frame = new Frame(frameOf(TEAM.refunds.answer(call)))
  const detail = state === 'approval' ? '<span class="f-detail">Waiting for approval</span>' : ''
  const head = `<header class="l-head">${disc(isBack ? 'chevron.left' : TEAM.refunds.icon)}<span class="f-words"><b class="f-title">${title}</b>${detail}</span><span class="f-grow"></span>${disc('xmark')}</header>`
  return `<section class="f-surface w-sheet l-sheet l-${state}">${head}${frame.isForm ? form(frame) : sheet(frame)}</section>`
}

/** The body of the page that shows `state` in the look `name`. */
export function lookOf(name: string, state: string): string {
  const isHome = state === 'home'
  const front = isHome ? '' : `<div class="l-front">${opened(state)}${hints(state)}</div>`
  if (name === 'a') return `<div class="l-a">${isHome ? `${panel(true)}${hints(state)}` : front}</div>`
  if (name === 'b') return `<div class="l-b${isHome ? '' : ' l-open'}">${panel(isHome)}${front || `<div class="l-front">${hints(state)}</div>`}</div>`
  return `<div class="l-c${isHome ? '' : ' l-open'}"><header class="l-bar"><b>Acme</b>${search(isHome)}<span class="l-me">M</span></header>${cards()}${front}</div>`
}
