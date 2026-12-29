import { type Block, value } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { form, sheet } from '../../frame/html/sheet.ts'
import { icon } from '../../frame/html/words.ts'
import type { State } from '../view.ts'

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export interface Sheet {
  id: number
  route: string
  title?: string
  frame?: Frame
  item?: Block
  query: string
  typed: Record<string, string[]>
  error?: string
  /** The name of the row or the button that a person last had here. */
  chosen?: string
  /** How many times it was asked for, so a late answer never takes the place of a newer one. */
  asks: number
}

/** What the page shows of the open spot: its sheets, the place of the shown one, whether its menu has a line, and whether that sheet can be searched. */
export interface OpenState {
  id: string
  title: string
  icon: string
  sheets: Sheet[]
  at: number
  hasActions: boolean
  searches: boolean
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
    return to ? `<button type="button" class="w-edge ${side < 0 ? 'w-behind-edge' : 'w-ahead-edge'}" tabindex="-1" data-key="edge:${to.id}" data-act="turn" data-by="${by}" style="--at:${index}" aria-label="${escaped(`${side < 0 ? 'Back' : 'Forward'} to ${titleOf(to, spot)}`)}" data-tip="${escaped(titleOf(to, spot))}"><i class="f-surface"></i></button>` : ''
  })).join('')
}

/** The sheet of the open spot, over the board, with a bar for each sheet beside it. */
export function opened({ spot, isBusy, waits, now, isPhone }: State): string {
  const shown = spot?.sheets[spot.at]
  if (!spot || !shown) return ''
  const { sheets, at, hasActions, searches } = spot
  const frame = shown.frame?.at(now)
  const head = frame?.tree.root
  const isForm = frame?.isForm === true
  const title = titleOf(shown, spot)
  const detail = head && value(head, 'detail')
  const progress = Number(head && value(head, 'progress'))
  const search = searches && !isForm ? `<input type="search" class="f-field w-text w-search" data-search aria-label="Search" placeholder="Search" value="${escaped(shown.query)}" autocomplete="off">` : ''
  const body = frame === undefined ? (shown.error ? `<p class="w-error" role="alert">${escaped(shown.error)}</p>` : '<p class="w-empty">Loading…</p>')
    : isForm ? form(frame, shown.typed, shown.error) : sheet(frame, shown.query)
  const lead = isPhone && at > 0 ? `<button type="button" class="w-tool" data-act="turn" data-by="-1" aria-label="${escaped(`Back to ${titleOf(sheets[at - 1], spot)}`)}">${icon('chevron.left')}</button>` : icon((head && value(head, 'icon')) ?? spot.icon, 'f-glyph')
  return `<div class="w-over" data-key="over"><div class="w-shade" data-act="spots"></div><div class="w-flow" data-key="flow"><main class="f-surface w-sheet" data-key="sheet:${shown.id}" aria-label="${escaped(title)}"${isBusy ? ' aria-busy="true"' : ''}><header class="w-head">${lead}<span class="f-words"><h1 class="f-title f-truncate">${escaped(title)}</h1>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${waits ? `<span class="w-busy" data-key="busy" role="status">${escaped(waits)}</span>` : ''}${hasActions && !isForm ? button('actions', 'Actions', 'ellipsis') : ''}${button('spots', 'Close', 'xmark')}</header>${progress > 0 && progress <= 1 ? `<span class="f-bar w-progress"><i style="left:0;width:${progress * 100}%;background:var(--f-accent)"></i></span>` : ''}${search}<div class="w-body">${body}</div></main>${isPhone ? '' : bars(spot)}</div></div>`
}
