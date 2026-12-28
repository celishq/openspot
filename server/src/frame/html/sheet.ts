import { type Block, blocks, id, PART_WORDS, value, word } from '../blocks.ts'
import { control, fills, wide } from './controls.ts'
import { attrs, CARD_RADIUS, controlLook, icon, isRound, line, type Live, PADDING, part, type Place, root, toneColour, toneOf, trend } from './draw.ts'
import { escaped } from './escaped.ts'
import { menuOf } from '../menu.ts'
import { reading } from './number.ts'
import type { Look } from '../style.ts'
import { type Node, readFrame, type Row, type Tree } from '../tree.ts'

/** What a person sees of a shortcut that a browser lets a page take. */
const KEYS: Record<string, string> = { 'cmd+return': '⌘↩' }

/** The words of the button or the item `block`: its title, or else its id. */
export const labelOf = (block: Block) => value(block, 'title') ?? id(block).charAt(0).toUpperCase() + id(block).slice(1)

/** The words of a block that the page draws, or that draw nothing. */
const DRAWN = new Set([...PART_WORDS, 'frame', 'form', 'error', 'out', 'option', 'part', 'peek', 'end', 'call', 'link'])

const keyOf = (block: Block) => {
  const key = KEYS[value(block, 'shortcut') ?? '']
  return key ? `<kbd class="w-key" aria-hidden="true">${key}</kbd>` : ''
}

function button(node: Node, look: Look): string {
  const { block } = node
  const pressed = ` data-press="${escaped(node.id)}"`
  const kind = controlLook(look)
  const words = `${icon(value(block, 'icon'))}<span class="f-title">${escaped(labelOf(block))}</span>`
  if (isRound(block, look)) return `<button type="button"${pressed} class="f-round w-round${kind === 'bare' ? ' f-bare' : kind === 'strong' ? ' f-strong' : ''}" title="${escaped(labelOf(block))}" aria-label="${escaped(labelOf(block))}">${icon(value(block, 'icon'))}</button>`
  const tone = toneOf(look)
  if (tone) return wide(words + keyOf(block), pressed, ['w-toned'], [`background:var(--f-${tone})`])
  if (kind === 'chip') return `<button type="button"${pressed} class="f-chip-button">${words}</button>`
  if (kind === 'bare' || kind === 'tile') return `<button type="button"${pressed} class="w-line${kind === 'tile' ? ' w-tile' : ''}">${line(block)}</button>`
  return wide(words + keyOf(block), pressed, kind === 'strong' ? ['f-strong'] : [])
}

function field(node: Node): string {
  const { block } = node
  const title = value(block, 'title')
  const words = title ? `<span class="${fills(block) ? 'w-label' : 'f-title f-truncate'}">${escaped(title)}</span>` : ''
  if (fills(block)) return `<label class="w-field">${words}${control(block)}</label>`
  return `<label class="f-line">${icon(value(block, 'icon'), 'f-icon f-secondary f-symbol')}${words}<span class="f-grow"></span>${control(block)}</label>`
}

function row({ block }: Row, hasMenu: boolean): string {
  const kind = block.fields[0].key
  const title = value(block, 'title') ?? (kind === 'text' ? value(block, 'value') : undefined) ?? id(block)
  const detail = value(block, 'detail')
  const tone = toneColour(value(block, 'tone') ?? value(block, 'color'))
  const picture = value(block, 'icon') ? `<span class="f-row-icon">${icon(value(block, 'icon'))}${tone ? `<i class="f-tone-dot" style="background:${tone}"></i>` : ''}</span>` : ''
  let end = value(block, 'checked') === 'true' ? '<span class="f-check">✓</span>' : ''
  if (kind === 'number' || kind === 'series') {
    const read = reading(block)
    end = read.series ? `<span class="f-row-trend">${trend(read.scaled, tone ?? 'var(--f-ink)')}</span>` : `<span class="f-value">${escaped(read.text)}</span>`
  }
  const inside = `${picture}<span class="f-words"><span class="f-title f-truncate">${escaped(title)}</span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${end}`
  const key = ` data-key="row:${escaped(id(block))}"`
  if (kind !== 'item' || value(block, 'selectable') === 'false') return `<div class="f-row"${key} role="listitem">${inside}</div>`
  const more = hasMenu ? `<button type="button" class="w-more" data-more="${escaped(id(block))}" aria-label="Actions of ${escaped(title)}">${icon('ellipsis')}</button>` : ''
  return `<div class="f-row w-row"${key} role="listitem"><button type="button" class="w-press" data-press="${escaped(id(block))}">${inside}</button>${more}</div>`
}

/** Whether every word of `query` starts a word of the item, or is in its title. */
function finds({ block }: Row, query: string): boolean {
  const text = block.fields.filter(({ key }) => ['item', 'title', 'detail', 'keywords'].includes(key)).map((one) => one.value).join(' ').toLowerCase()
  return query.toLowerCase().split(/\s+/).every((word) => text.includes(word))
}

/** The rows of a list that `query` finds, those pinned at the top or the bottom outside it, under the titles of their groups. */
function list(rows: Row[], query: string, menus: (block: Block) => Block[], columns?: number): string {
  const pinned = (pin: string) => rows.filter(({ block }) => value(block, 'pin') === pin)
  const middle = rows.filter((one) => !value(one.block, 'pin') && finds(one, query))
  let section: string | undefined
  const drawn = [...pinned('top'), ...middle, ...pinned('bottom')].map((one) => {
    const head = one.section && one.section !== section ? `<h3 class="f-section" data-key="section:${escaped(one.section)}">${escaped(one.section)}</h3>` : ''
    section = one.section
    return head + row(one, menus(one.block).length > 0)
  })
  if (!drawn.length) return `<p class="w-empty" data-key="empty">${query ? 'No results' : 'Nothing here yet'}</p>`
  return `<div${attrs(['f-rows', columns ? 'w-grid' : ''], columns ? [`grid-template-columns:repeat(${columns},minmax(0,1fr))`] : [])} role="list">${drawn.join('')}</div>`
}

/** The kinds of the frame `text` that only a view of the Mac app draws. */
const viewsOf = (text: string) => blocks(text).map(word).filter((kind) => !DRAWN.has(kind) && !kind.startsWith('out.'))

/** The frame `text` drawn as a sheet of a web page, its list less the items that `query` doesn't find. */
export function sheet(text: string, query = ''): string {
  const tree = readFrame(text, viewsOf(text))
  const menu = menuOf(text)
  const rows = (of: Tree, columns?: number) => list(of.rows, query.trim(), menu.ofItem, columns)
  const live: Live = { button, field, rows: (of, look) => rows(of, look.arrangement === 'grid' ? look.columns ?? 1 : undefined) }
  const place: Place = { active: new Set(['sheet']), radius: CARD_RADIUS, live }
  if (tree.written) return root(tree, place, { top: { steps: PADDING / 4 }, right: { steps: PADDING / 4 }, bottom: { steps: PADDING / 4 }, left: { steps: PADDING / 4 } })
  const nodes = tree.children.map((key) => tree.nodes.get(key)).filter((node): node is Node => node !== undefined && node.kind !== 'button')
  const parts = nodes.map((node) => part(tree, node, place, 'column')).join('')
  return `<div class="f-root w-plain">${tree.rows.length || !nodes.length ? rows(tree) : ''}${parts}</div>`
}

/** The form `text`, each field with what `typed` holds of it, `error` under them when the last save was refused, and Save. */
export function form(text: string, typed: Record<string, string[]> = {}, error?: string): string {
  const { root: head, nodes, children } = readFrame(text)
  if (!head) return ''
  const parts = children.map((key) => nodes.get(key)).filter((node): node is Node => node !== undefined)
  const save = nodes.get(id(head))
  const fields = parts.filter((node) => node.kind === 'field' || node.kind === 'choice').map(({ block, id: name }) => {
    const beside = fills(block) ? '' : ' w-beside'
    return `<label class="w-field${beside}" data-key="${escaped(name)}"><span class="w-label">${escaped(labelOf(block))}</span>${control(block, typed[name])}</label>`
  })
  const words = parts.filter((node) => node.kind === 'text').map(({ block }) => `<p class="f-secondary">${escaped(value(block, 'value') ?? '')}</p>`)
  return `<form class="w-form" data-form="${escaped(id(head))}" novalidate>${words.join('')}${fields.join('')}${error ? `<p class="w-error" role="alert">${escaped(error)}</p>` : ''}<button type="submit" class="w-button f-strong"><span class="f-title">${escaped(save ? labelOf(save.block) : 'Save')}</span><kbd class="w-key" aria-hidden="true">⌘↩</kbd></button></form>`
}
