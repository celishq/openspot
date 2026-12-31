import type { AddedFile } from '../added-file.ts'
import { id, labelOf, value } from '../blocks.ts'
import type { Frame } from '../frame.ts'
import type { Node, Tree } from '../tree.ts'
import { liveButton } from './button.ts'
import { control, fills, liveField } from './controls.ts'
import { escaped } from './escaped.ts'
import { fileField, filesTaken } from './file-field.ts'
import { list } from './list.ts'
import { type Controls, part, type Place, root } from './part.ts'
import { CARD_RADIUS, PADDING } from './sizes.ts'
import type { Table } from './table.ts'

/** How a sheet of a web page shows its list: less the items that `query` doesn't find, unless its spot `findsRows` itself, and as a `table` where one fits. */
export interface Shown {
  query?: string
  findsRows?: boolean
  table?: Table
  /** The ids of the rows that a person selected, in a list that takes a selection. */
  selected?: ReadonlySet<string>
}

/** `frame` drawn as a sheet of a web page. */
export function sheet({ laid: tree, columns }: Frame, { query = '', findsRows = false, table, selected }: Shown = {}): string {
  const rows = (of: Tree, perLine?: number) => list(of.rows, { query: query.trim(), findsRows, perLine, ...(perLine ? {} : { table, amount: columns?.amount, selected }) })
  const live: Controls = { button: liveButton, field: ({ block }) => liveField(block), rows: (of, look) => rows(of, look.arrangement === 'grid' ? look.columns ?? 1 : undefined) }
  const place: Place = { active: new Set(['sheet']), radius: CARD_RADIUS, live }
  if (tree.written) return root(tree, place, { top: { steps: PADDING / 4 }, right: { steps: PADDING / 4 }, bottom: { steps: PADDING / 4 }, left: { steps: PADDING / 4 } })
  const nodes = tree.children.map((key) => tree.nodes.get(key)).filter((node): node is Node => node !== undefined && node.kind !== 'button')
  const parts = nodes.map((node) => part(tree, node, place, 'column')).join('')
  return `<div class="f-root w-plain">${tree.rows.length || !nodes.length ? rows(tree) : ''}${parts}</div>`
}

/** The buttons at the foot of `frame`, as a sheet shows them under what scrolls. */
export function footButtons({ footButtons: buttons }: Frame): string {
  const drawn = buttons.map((block) => `<button type="button" class="w-button${value(block, 'destructive') === 'true' ? ' w-bad' : ''}" data-press="${escaped(id(block))}"><span class="f-title">${escaped(labelOf(block))}</span></button>`)
  return drawn.length ? `<footer class="w-foot-buttons">${drawn.join('')}</footer>` : ''
}

/** The form that `frame` is, each field with what `typed` holds of it or the files `added` to it, `error` under them when the last save was refused, and Save. */
export function form({ tree: { root: head, nodes, children } }: Frame, typed: Record<string, string[]> = {}, error?: string, added: Record<string, AddedFile[]> = {}): string {
  if (!head) return ''
  const parts = children.map((key) => nodes.get(key)).filter((node): node is Node => node !== undefined)
  const save = nodes.get(id(head))
  const fields = parts.filter((node) => node.kind === 'field' || node.kind === 'choice').map(({ block, id: name }) => {
    if (filesTaken(block)) return fileField(block, labelOf(block), added[name] ?? [])
    const beside = fills(block) ? '' : ' w-beside'
    return `<label class="w-field${beside}" data-key="${escaped(name)}"><span class="w-label">${escaped(labelOf(block))}</span>${control(block, typed[name])}</label>`
  })
  const words = parts.filter((node) => node.kind === 'text').map(({ block }) => `<p class="f-secondary">${escaped(value(block, 'value') ?? '')}</p>`)
  return `<form class="w-form" data-form="${escaped(id(head))}" novalidate>${words.join('')}${fields.join('')}${error ? `<p class="w-error" role="alert">${escaped(error)}</p>` : ''}<button type="submit" class="w-button f-strong"><span class="f-title">${escaped(save ? labelOf(save.block) : 'Save')}</span><kbd class="w-key" aria-hidden="true">⌘↩</kbd></button></form>`
}
