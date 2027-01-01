import { value } from '../../frame/blocks.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { footButtons, form, sheet } from '../../frame/html/sheet.ts'
import { header, icon } from '../../frame/html/words.ts'
import type { Table } from '../../frame/html/table.ts'
import { Glass } from '../motion/glass.ts'
import type { State } from '../view.ts'
import { type Hints, hints } from './hints.ts'
import type { LongList } from './long-list.ts'
import type { Sheet } from './sheet.ts'

/** What the page shows of the open spot: its sheets, the place of the shown one, whether that sheet can be searched, and whether the spot itself finds its rows. */
export interface OpenState {
  id: string
  title: string
  icon: string
  sheets: Sheet[]
  at: number
  searches: boolean
  findsRows: boolean
  /** The columns of the shown sheet's list, when they fit. */
  table?: Table
  /** How wide the shown sheet is, in points, unless it's as wide as any. */
  width?: number
  /** The ids of the rows that are selected in the shown sheet, when its list takes a selection. */
  selected?: ReadonlySet<string>
  /** What its keys do, unless it's a form, whose buttons say theirs. */
  hints?: Hints
}

const button = (act: string, label: string, name: string, classes = 'w-tool') => `<button type="button" class="${classes}" data-act="${act}" aria-label="${escaped(label)}" title="${escaped(label)}">${icon(name)}</button>`

/** How many sheets show as a bar on each side of the shown one. */
const BARS = 3

const titleOf = ({ frame, title }: Sheet, spot: OpenState) => (frame?.tree.root && value(frame.tree.root, 'title')) ?? title ?? spot.title

/** The sheets behind the shown one and those ahead, each as a bar beside it that leads there. */
function bars(spot: OpenState): string {
  return [-1, 1].flatMap((side) => Array.from({ length: BARS }, (_, index) => {
    const by = side * (index + 1)
    const to = spot.sheets[spot.at + by]
    return to ? `<button type="button" class="w-edge ${side < 0 ? 'w-behind-edge' : 'w-ahead-edge'}" tabindex="-1" data-key="edge:${to.id}" data-turn="${by}" style="--at:${index}" aria-label="${escaped(`${side < 0 ? 'Back' : 'Forward'} to ${titleOf(to, spot)}`)}" data-tip="${escaped(titleOf(to, spot))}"><i class="f-surface"></i></button>` : ''
  })).join('')
}

/** What stands after the last row while the next ones come, or when they didn't. */
function after(list?: LongList): string {
  if (list?.error) return `<p class="w-more" data-key="more" role="alert"><span class="w-error">${escaped(list.error)}</span> <button type="button" class="w-link" data-act="retry">Try again</button></p>`
  return list?.isSlow ? '<p class="w-more" data-key="more" role="status">Loading…</p>' : ''
}

/** The sheet of the open spot, over the board, with a bar for each sheet beside it and its keys below. */
export function opened({ spot, isBusy, waits, now, isPhone, isShutting, menu }: State): string {
  const shown = spot?.sheets[spot.at]
  if (!spot || !shown) return ''
  const { sheets, at, searches } = spot
  const frame = shown.frame?.at(now)
  const head = frame?.tree.root
  const isForm = frame?.isForm === true
  const title = titleOf(shown, spot)
  const detail = head && value(head, 'detail')
  const progress = Number(head && value(head, 'progress'))
  const search = searches && !isForm ? `<input type="search" class="f-field w-text w-search" data-search aria-label="Search" placeholder="Search" value="${escaped(shown.query)}" autocomplete="off">` : ''
  const body = frame === undefined ? (shown.error ? `<p class="w-error" role="alert">${escaped(shown.error)}</p>` : '<p class="w-empty">Loading…</p>')
    : isForm ? form(frame, shown.typed, shown.error, shown.files?.shown) : (shown.list?.isOutdated && shown.list.error ? '' : sheet(frame, { query: shown.query, findsRows: spot.findsRows, table: spot.table, selected: spot.selected })) + after(shown.list)
  const lead = isPhone && at > 0 ? `<button type="button" class="w-tool" data-turn="-1" aria-label="${escaped(`Back to ${titleOf(sheets[at - 1], spot)}`)}">${icon('chevron.left')}</button>` : icon((head && value(head, 'icon')) ?? spot.icon, 'f-glyph')
  return `<div class="w-over" data-key="over"${isShutting ? ' inert' : ''}><div class="w-shade" data-act="close-spot"></div><div class="w-flow" data-key="flow"${spot.width ? ` style="--w-sheet:${spot.width}px"` : ''}>${Glass.around(`<main class="f-surface w-sheet" data-key="sheet:${shown.id}" aria-label="${escaped(title)}"${isBusy ? ' aria-busy="true"' : ''}><header class="w-head">${header({ picture: lead, title, detail, tag: 'h1' })}<span class="f-grow"></span>${waits ? `<span class="w-busy" data-key="busy" role="status">${escaped(waits)}</span>` : ''}${button('close-spot', 'Close', 'xmark')}</header>${progress > 0 && progress <= 1 ? `<span class="f-bar w-progress"><i style="left:0;width:${progress * 100}%;background:var(--f-accent)"></i></span>` : ''}${search}<div class="w-body">${body}</div>${frame && !isForm ? footButtons(frame) : ''}</main>`)}${isPhone ? '' : bars(spot)}${spot.hints ? hints(spot.hints, { isPhone, isMenuOpen: menu !== undefined }) : ''}</div></div>`
}
