import { blocks, id, labelOf, PART_WORDS, value, word } from '../blocks.ts'
import { menuOf } from '../menu.ts'
import { type Node, readFrame, type Tree } from '../tree.ts'
import { liveButton } from './button.ts'
import { control, fills, liveField } from './controls.ts'
import { escaped } from './escaped.ts'
import { list } from './list.ts'
import { type Controls, part, type Place, root } from './part.ts'
import { CARD_RADIUS, PADDING } from './sizes.ts'

/** The words of a block that the page draws, or that draw nothing. */
const DRAWN = new Set([...PART_WORDS, 'frame', 'form', 'error', 'out', 'option', 'part', 'peek', 'end', 'call', 'link'])

/** The kinds of the frame `text` that only a view of the Mac app draws. */
const viewsOf = (text: string) => blocks(text).map(word).filter((kind) => !DRAWN.has(kind) && !kind.startsWith('out.'))

/** The frame `text` drawn as a sheet of a web page, its list less the items that `query` doesn't find. */
export function sheet(text: string, query = ''): string {
  const tree = readFrame(text, viewsOf(text))
  const menu = menuOf(text)
  const rows = (of: Tree, columns?: number) => list(of.rows, { query: query.trim(), menuOf: menu.ofItem, columns })
  const live: Controls = { button: liveButton, field: ({ block }) => liveField(block), rows: (of, look) => rows(of, look.arrangement === 'grid' ? look.columns ?? 1 : undefined) }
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
