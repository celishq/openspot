import { type Block, blocks, grouped, id, PART_WORDS, patched, value, word } from './blocks.ts'
import { resolved, style, type Style, type Variant } from './style.ts'

/** A part of a frame placed in its tree, with its parent and the parts inside it. */
export interface Node {
  id: string
  kind: string
  parent?: string
  block: Block
  style: Style
  children: string[]
}

/** A row of a frame's list, with the title of the group it sits in. */
export interface Row {
  block: Block
  section?: string
}

/** A frame read as the app reads it: its root, its parts in a tree, its list of rows, the box whose pages a card shows one at a time, and what it could not read. */
export interface Tree {
  root?: Block
  style: Style
  written: boolean
  children: string[]
  nodes: Map<string, Node>
  rows: Row[]
  places: Set<Variant>
  stack?: string
  faults: string[]
}

const MARKS = new Set(['end', 'call', 'link'])
const ROWS = new Set(['item', 'text', 'number', 'series', 'picture'])

/** Whether a part sits in a list, by the kinds of its parent and grandparent: in items, or in a box in items. */
export const inList = (parent?: string, grandparent?: string) => parent === 'items' || (parent === 'box' && grandparent === 'items')

/** Whether a block starts the frame's root: frame=, form=, error= or an out. key. */
const startsRoot = (block: Block) => ['frame', 'form', 'error'].includes(word(block)) || word(block).startsWith('out.')

/** Whether a block is the search field, which the panel draws as its own. */
const isSearch = (block: Block) => word(block) === 'field' && value(block, 'variant') === 'search'

/** Reads a frame, knowing the words of the spot's own views, such as chart. */
export const readFrame = (text: string, views: string[] = []): Tree => treeOf(patched(grouped(blocks(text))), views)

/** The tree of the blocks `read`, knowing the words of the spot's own `views`. */
export function treeOf(read: Block[], views: string[]): Tree {
  const kinds = new Set([...PART_WORDS, ...views])
  const root = read.find(startsRoot)
  const rootStyle = style(value(root ?? { fields: [], children: [] }, 'class'))
  const faults = rootStyle.unknown.map((name) => `the root has an unknown class: ${name}`)
  const found = new Map<string, Block>()
  const order: string[] = []
  for (const block of read) {
    if (block === root || MARKS.has(word(block)) || isSearch(block)) continue
    if (!kinds.has(word(block)) && !['option', 'part', 'peek'].includes(word(block))) {
      faults.push(`a block starts with a word no part has: ${word(block)}`)
      continue
    }
    if (!kinds.has(word(block)) || !id(block) || (word(block) === 'button' && value(block, 'scope') !== undefined) || found.has(id(block))) continue
    found.set(id(block), block)
    order.push(id(block))
  }
  const written = value(root ?? { fields: [], children: [] }, 'class') !== undefined || order.some((key) => word(found.get(key)!) === 'items')
  const parents = new Map<string, string>()
  for (const key of order) {
    const parent = value(found.get(key)!, 'parent')
    if (parent && parent !== key && found.has(parent)) parents.set(key, parent)
  }
  for (const key of order) {
    const seen = new Set<string>()
    for (let at = parents.get(key); at && !seen.has(at); at = parents.get(at)) {
      seen.add(at)
      if (at === key) { parents.delete(key); break }
    }
  }
  const held = new Map<string, string[]>()
  const children: string[] = []
  for (const key of order) {
    const parent = parents.get(key)
    if (parent) held.set(parent, [...(held.get(parent) ?? []), key])
    else children.push(key)
  }
  const kindOf = (key?: string) => (key ? word(found.get(key)!) : undefined)
  const places = new Set<Variant>(rootStyle.named)
  const nodes = new Map<string, Node>()
  const rows: Row[] = []
  for (const key of order) {
    const block = found.get(key)!
    const kind = word(block)
    const read = style(value(block, 'class'))
    faults.push(...read.unknown.map((name) => `the part ${key} has an unknown class: ${name}`))
    for (const place of read.named) places.add(place)
    const parent = parents.get(key)
    if ((kind === 'item' && !held.has(key) && inList(kindOf(parent), kindOf(parent && parents.get(parent)))) || (!written && !parent && ROWS.has(kind))) {
      rows.push({ block, section: kindOf(parent) === 'box' ? value(found.get(parent!)!, 'title') : undefined })
      continue
    }
    nodes.set(key, { id: key, kind, parent, block, style: read, children: held.get(key) ?? [] })
  }
  if (!written && places.size) {
    for (const row of rows.splice(0)) nodes.set(id(row.block), { id: id(row.block), kind: word(row.block), block: row.block, style: style(value(row.block, 'class')), children: [] })
  }
  const stack = order.find((key) => nodes.get(key)?.kind === 'box' && value(nodes.get(key)!.block, 'role') === 'stack')
  return { root, style: rootStyle, written, children: children.filter((key) => nodes.has(key)), nodes, rows, places, stack, faults }
}

/** Whether a frame draws on a card of a size: some class names it, or card, and a part outside the list shows there. */
export function drawsOn(tree: Tree, size: Variant): boolean {
  const active = new Set<Variant>(['card', size])
  if (!tree.places.has('card') && !tree.places.has(size)) return false
  const shows = (key: string): boolean => {
    const node = tree.nodes.get(key)!
    if (node.kind === 'items' || resolved(node.style, active).hidden) return false
    return node.kind !== 'box' || node.children.some(shows)
  }
  return !resolved(tree.style, active).hidden && tree.children.some(shows)
}
