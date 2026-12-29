import { type Block, id, value } from '../blocks.ts'
import type { Row } from '../tree.ts'
import { attrs } from './css.ts'
import { escaped } from './escaped.ts'
import { reading, trend } from './number.ts'
import { icon, toneColour } from './words.ts'

/** A list that a person uses: what they search it for, the menu of each item, and its columns when it's a grid. */
export interface LiveList {
  query: string
  menuOf: (item: Block) => Block[]
  columns?: number
}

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
  const inside = `${picture}<span class="f-words"><span class="f-title f-truncate">${escaped(title)}</span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${endOf(block)}`
  const key = live ? ` data-key="row:${escaped(id(block))}"` : ''
  if (!live || kind !== 'item' || value(block, 'selectable') === 'false') return `<div class="f-row"${key} role="listitem">${inside}</div>`
  const more = live.menuOf(block).length ? `<button type="button" class="w-more" data-more="${escaped(id(block))}" aria-label="Actions of ${escaped(title)}">${icon('ellipsis')}</button>` : ''
  return `<div class="f-row w-row"${key} role="listitem"><button type="button" class="w-press" data-press="${escaped(id(block))}">${inside}</button>${more}</div>`
}

/** Whether every word of `query` starts a word of the item, or is in its title. */
function finds({ block }: Row, query: string): boolean {
  const text = block.fields.filter(({ key }) => ['item', 'title', 'detail', 'keywords'].includes(key)).map((one) => one.value).join(' ').toLowerCase()
  return query.toLowerCase().split(/\s+/).every((word) => text.includes(word))
}

/** The rows of a list under the titles of their groups, those pinned to the bottom under a rule. A live list shows only those that its query finds, but always the pinned ones. */
export function list(rows: Row[], live?: LiveList): string {
  const pinned = (pin: string) => rows.filter(({ block }) => value(block, 'pin') === pin)
  const middle = rows.filter((one) => !value(one.block, 'pin') && (!live || finds(one, live.query)))
  const [top, bottom] = [pinned('top'), pinned('bottom')]
  let section: string | undefined
  const drawn = [...top, ...middle, ...bottom].map((one) => {
    const rule = one === bottom[0] && middle.length && !live?.columns ? '<i class="f-pin-rule" data-key="pin-rule"></i>' : ''
    const head = one.section && one.section !== section ? `<h3 class="f-section" data-key="section:${escaped(one.section)}">${escaped(one.section)}</h3>` : ''
    section = one.section
    return rule + head + row(one, live)
  })
  if (live && !drawn.length) return `<p class="w-empty" data-key="empty">${live.query ? 'No results' : 'Nothing here yet'}</p>`
  return `<div${attrs(['f-rows', live?.columns ? 'w-grid' : ''], live?.columns ? [`grid-template-columns:repeat(${live.columns},minmax(0,1fr))`] : [])} role="list">${drawn.join('')}</div>`
}
