import { type Block, id, isHeading, value } from '../blocks.ts'
import { cell, type Column } from '../columns.ts'
import type { Row } from '../tree.ts'
import { attrs } from './css.ts'
import { escaped } from './escaped.ts'
import { reading, trend } from './number.ts'
import { cells, type Table, titles } from './table.ts'
import { header, icon, toneColour } from './words.ts'

/** A list that a person uses: what they search it for, whether its spot finds the rows for that itself, how many items a line of its grid has, and the table that it's drawn as, or else the column that each row shows at its end. */
export interface LiveList {
  query: string
  findsRows?: boolean
  perLine?: number
  table?: Table
  amount?: Column
  /** The ids of the rows that are selected, in a list whose rows can be. */
  selected?: ReadonlySet<string>
}

const MARK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="4"><path d="M20 6 9 17l-5-5"/></svg>'

/** What a row shows at its end: a number, the bars of a series, or the check of an item. */
export function endOf(block: Block): string {
  if (block.fields[0].key !== 'number' && block.fields[0].key !== 'series') return value(block, 'checked') === 'true' ? '<span class="f-check">✓</span>' : ''
  const read = reading(block)
  const tone = toneColour(value(block, 'tone'))
  return read.series ? `<span class="f-row-trend">${trend(read.scaled, tone ?? 'var(--f-ink)')}</span>` : `<span class="f-value"${tone ? ` style="color:${tone}"` : ''}>${escaped(read.text)}</span>`
}

/** A row, a line on a tile with its picture, its words and its end; in a live list, one that a person can press. */
function row({ block }: Row, live?: LiveList): string {
  const kind = block.fields[0].key
  const title = value(block, 'title') ?? (kind === 'text' ? value(block, 'value') : undefined) ?? id(block)
  const detail = value(block, 'detail')
  const dot = toneColour(value(block, 'tone') ?? value(block, 'color'))
  const picture = value(block, 'icon') ? `<span class="f-row-icon">${icon(value(block, 'icon'))}${dot ? `<i class="f-tone-dot" style="background:${dot}"></i>` : ''}</span>` : ''
  const amount = live?.amount && cell(block, live.amount)
  const inside = live?.table ? cells(block, live.table) : `${header({ picture, title, detail })}<span class="f-grow"></span>${amount ? `<span class="w-amount">${escaped(amount)}</span>` : ''}${endOf(block)}`
  const key = live ? ` data-key="row:${escaped(id(block))}"` : ''
  const selects = live?.selected !== undefined && !value(block, 'pin')
  if (!live || kind !== 'item' || value(block, 'selectable') === 'false') return `<div class="f-row"${key} role="listitem">${inside}</div>`
  const isSelected = live.selected?.has(id(block)) === true
  return `<div class="f-row w-row${isSelected ? ' w-selected' : ''}"${key} role="listitem"><button type="button" class="w-press" data-press="${escaped(id(block))}"${selects ? ` aria-pressed="${isSelected}"` : ''}>${selects ? `<i class="w-check" aria-hidden="true">${isSelected ? MARK : ''}</i>` : ''}${inside}</button></div>`
}

/** A small heading over the rows that follow: the icon and the name of what they're of, which a person presses to open it. */
function heading(block: Block, isLive: boolean): string {
  const opens = isLive && value(block, 'selectable') !== 'false'
  const inside = `${icon(value(block, 'icon'))}<h3 class="f-truncate">${escaped(value(block, 'title') ?? id(block))}</h3>${opens ? icon('chevron.right') : ''}`
  return `<div class="f-heading" data-key="row:${escaped(id(block))}" role="listitem">${opens ? `<button type="button" class="w-press" data-press="${escaped(id(block))}">${inside}</button>` : `<span>${inside}</span>`}</div>`
}

/** Whether every word of `query` starts a word of the item, or is in its title. */
export function finds({ block }: Row, query: string): boolean {
  const text = block.fields.filter(({ key }) => ['item', 'title', 'detail', 'keywords'].includes(key)).map((one) => one.value).join(' ').toLowerCase()
  return query.toLowerCase().split(/\s+/).every((word) => text.includes(word))
}

/** The rows of a list under the titles of their groups, those pinned to the bottom under a rule. A live list shows only those that its query finds, but always the pinned ones, and all of them when its spot found them. */
export function list(rows: Row[], live?: LiveList): string {
  const pinned = (pin: string) => rows.filter(({ block }) => value(block, 'pin') === pin)
  const found = rows.filter((one) => !value(one.block, 'pin') && (isHeading(one.block) || !live || live.findsRows || finds(one, live.query)))
  const middle = live?.query ? found.filter((one, at) => !isHeading(one.block) || (found[at + 1] && !isHeading(found[at + 1].block))) : found
  const [top, bottom] = [pinned('top'), pinned('bottom')]
  let section: string | undefined
  const drawn = [...top, ...middle, ...bottom].map((one) => {
    const rule = one === bottom[0] && middle.length && !live?.perLine ? '<i class="f-pin-rule" data-key="pin-rule"></i>' : ''
    const head = one.section && one.section !== section ? `<h3 class="f-section" data-key="section:${escaped(one.section)}">${escaped(one.section)}</h3>` : ''
    section = one.section
    return rule + head + (isHeading(one.block) ? heading(one.block, live !== undefined) : row(one, live))
  })
  if (live && !drawn.length) return `<p class="w-empty" data-key="empty">${live.query ? 'No results' : 'Nothing here yet'}</p>`
  const css = live?.perLine ? [`grid-template-columns:repeat(${live.perLine},minmax(0,1fr))`] : []
  const inside = `<div${attrs(['f-rows', live?.perLine ? 'w-grid' : live?.table ? 'w-table' : ''], css)} role="list">${drawn.join('')}</div>`
  const marks = live?.selected ? ['w-selects'] : []
  if (!live?.table) return marks.length ? `<div${attrs(marks, [])}>${inside}</div>` : inside
  const { template, isTight, scrolls, isPinned, across } = live.table
  return `<div${attrs(['w-columns', ...marks, isTight ? 'w-tight' : '', scrolls ? 'w-scrolls' : '', isPinned ? 'w-pinned' : ''].filter(Boolean), [`--w-columns:${template}`, scrolls ? `width:${across}px` : ''])}>${titles(live.table)}${inside}</div>`
}
