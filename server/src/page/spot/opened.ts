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
  /** How many times it was asked for, so a late answer never takes the place of a newer one. */
  asks: number
}

/** What the page shows of the open spot: its sheets, whether its menu has a line, and whether the last sheet can be searched. */
export interface OpenState {
  id: string
  title: string
  icon: string
  sheets: Sheet[]
  hasActions: boolean
  searches: boolean
}

const button = (act: string, label: string, name: string, classes = 'w-tool') => `<button type="button" class="${classes}" data-act="${act}" aria-label="${escaped(label)}" title="${escaped(label)}">${icon(name)}</button>`

/** The sheet of the open spot, over the board. */
export function opened({ spot, isBusy, waits, now }: State): string {
  const shown = spot?.sheets.at(-1)
  if (!spot || !shown) return ''
  const { sheets, hasActions, searches } = spot
  const frame = shown.frame?.at(now)
  const head = frame?.tree.root
  const isForm = frame?.isForm === true
  const title = (head && value(head, 'title')) ?? shown.title ?? spot.title
  const detail = head && value(head, 'detail')
  const progress = Number(head && value(head, 'progress'))
  const search = searches && !isForm ? `<input type="search" class="f-field w-text w-search" data-search aria-label="Search" placeholder="Search" value="${escaped(shown.query)}" autocomplete="off">` : ''
  const body = frame === undefined ? (shown.error ? `<p class="w-error" role="alert">${escaped(shown.error)}</p>` : '<p class="w-empty">Loading…</p>')
    : isForm ? form(frame, shown.typed, shown.error) : sheet(frame, shown.query)
  const lead = sheets.length > 1 ? button('back', 'Back', 'chevron.left') : `<span class="w-tool">${icon((head && value(head, 'icon')) ?? spot.icon)}</span>`
  return `<div class="w-over" data-key="over"><div class="w-shade" data-act="spots"></div><main class="f-surface w-sheet" data-key="sheet:${shown.id}" aria-label="${escaped(title)}"${isBusy ? ' aria-busy="true"' : ''}><header class="w-head">${lead}<span class="f-words"><h1 class="f-title f-truncate">${escaped(title)}</h1>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${waits ? `<span class="w-busy" data-key="busy" role="status">${escaped(waits)}</span>` : ''}${hasActions && !isForm ? button('actions', 'Actions', 'ellipsis') : ''}${button('spots', 'Close', 'xmark')}</header>${progress > 0 && progress <= 1 ? `<span class="f-bar w-progress"><i style="left:0;width:${progress * 100}%;background:var(--f-accent)"></i></span>` : ''}${search}<div class="w-body">${body}</div></main></div>`
}
