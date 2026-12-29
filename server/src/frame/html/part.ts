import { type Block, PART_WORDS, value } from '../blocks.ts'
import { type Look, resolved, type Variant } from '../style.ts'
import type { Node, Tree } from '../tree.ts'
import { isFilled, stillButton } from './button.ts'
import { arranged, attrs, fitted, own, placed, px, words } from './css.ts'
import { escaped } from './escaped.ts'
import { fieldLook, stillField } from './field.ts'
import { list } from './list.ts'
import { colourOf, number } from './number.ts'
import { CELL, GLYPH_INSET, LIST_ROW } from './sizes.ts'
import { icon, MAC_WORDS, picture, titled } from './words.ts'

/** What draws the parts that a person can press or change, in place of their still pictures. */
export interface Controls {
  button: (node: Node, look: Look) => string
  field: (node: Node, look: Look) => string
  rows: (tree: Tree, look: Look) => string
}

/** Where a frame is drawn: the places and states its classes may name, the corner of the surface around it, and what draws its controls when they work. */
export interface Place {
  active: Set<Variant>
  radius: number
  colour?: string
  live?: Controls
}

/** Whether a part grows: as its classes or its grow= say, else when it is a list, a box of text or a spot's own view. */
function grows(node: Node, look: Look): boolean {
  if (look.grows !== undefined) return look.grows
  if (value(node.block, 'grow') !== undefined) return value(node.block, 'grow') === 'true'
  return node.kind === 'items' || (node.kind === 'field' && fieldLook(node.block) === 'multiline') || (!PART_WORDS.has(node.kind) && !look.height && !look.square)
}

/** How far a box of nothing but filled buttons reaches past the side padding of its card, so the bars keep one distance to every edge. */
function reach(tree: Tree, node: Node, place: Place): number {
  const bars = node.kind === 'box' && node.children.length > 0 && node.children.every((key) => {
    const child = tree.nodes.get(key)!
    return isFilled(child, resolved(child.style, new Set(['card'])))
  })
  return bars && place.active.has('card') && !place.active.has('small') ? GLYPH_INSET : 0
}

/** The natural height of a part whose content fills the room it gets, such as a number or a picture. */
const natural: Record<string, number> = { number: LIST_ROW, series: LIST_ROW, picture: CELL, items: LIST_ROW, icon: 24 }

/** The heading of a guide and the line under it. */
const guideHead = (block: Block) =>
  [['title', 'f-font-heading'], ['detail', 'f-secondary']].map(([key, face]) => (value(block, key) ? `<p class="${face}">${escaped(value(block, key)!)}</p>` : '')).join('')

/** The mark by which a page finds the part again when the frame changes; a still picture needs none. */
const keyed = (node: Node, place: Place) => (place.live ? ` data-key="${escaped(node.id)}"` : '')

/** One part of the tree, with the parts inside it, or nothing where its classes hide it. */
export function part(tree: Tree, node: Node, place: Place, parent: Look['arrangement'], room?: number): string {
  const look = resolved(node.style, place.active)
  if (look.hidden) return ''
  const colour = colourOf(value(node.block, 'color')?.split(',')[0]) ?? place.colour
  const here = { ...place, colour }
  const drawn = isFilled(node, look) || (place.live && node.kind === 'button' && !node.children.length) ? { ...look, fill: undefined, corner: undefined } : look
  const css = [...placed(look, parent, grows(node, look)), ...own(drawn, here)]
  const classes = ['f-part', `f-kind-${node.kind}`, ...words(look)]
  const fixed = look.height && typeof look.height === 'object' && 'steps' in look.height ? look.height.steps * 4 : undefined
  if (node.kind === 'box' || (node.kind === 'button' && node.children.length)) {
    const past = reach(tree, node, place)
    css.push(...arranged(look), 'position:relative', past ? `margin-inline:-${px(past)}` : '')
    const children = tree.stack === node.id ? node.children.filter((key) => tree.nodes.get(key)!.kind === 'box').slice(0, 1) : node.children
    const inside = children.map((key) => part(tree, tree.nodes.get(key)!, here, look.arrangement ?? 'column')).join('')
    const isGuide = place.live !== undefined && value(node.block, 'role') === 'guide'
    const head = isGuide ? guideHead(node.block) : ''
    if (isGuide) classes.push('w-guide')
    const pressed = place.live && (node.kind === 'button' || value(node.block, 'selectable') === 'true')
    return pressed ? `<button type="button"${keyed(node, place)} data-press="${escaped(node.id)}"${attrs(classes, css)}>${inside}</button>` : `<div${keyed(node, place)}${attrs(classes, css)}>${head}${inside}</div>`
  }
  if (natural[node.kind] !== undefined && parent !== 'grid' && !look.height && !grows(node, look) && !look.square) {
    css.push(`height:${px(natural[node.kind])}`)
  }
  let content: string
  switch (node.kind) {
    case 'text':
    case 'item': {
      const fit = fitted(value(node.block, 'value') ?? value(node.block, 'title') ?? '', look)
      if (fit) css.push(...fit.css)
      content = `${value(node.block, 'icon') ? icon(value(node.block, 'icon'), 'f-icon f-secondary f-symbol') : ''}${titled(node.block, look.ink ? undefined : colourOf(value(node.block, 'color')?.split(',')[0]), fit?.size)}`
      classes.push('f-text')
      break
    }
    case 'icon':
      content = icon(value(node.block, 'value') ?? value(node.block, 'icon'))
      break
    case 'picture':
      content = `<span class="f-picture${look.width ? ' f-fits' : ''}">${picture(value(node.block, 'value') ?? value(node.block, 'icon'), place.live !== undefined)}</span>`
      break
    case 'button':
      content = place.live?.button(node, look) ?? stillButton(node, look)
      break
    case 'choice':
      content = place.live?.field(node, look) ?? stillField(node.block, colour)
      break
    case 'field':
      content = place.live?.field(node, look) ?? stillField(node.block, colour)
      break
    case 'number':
    case 'series':
      content = number(node.block, fixed ?? room)
      break
    case 'items':
      content = place.live?.rows(tree, look) ?? list(tree.rows)
      break
    default:
      content = place.live ? `<span class="f-detail">${MAC_WORDS}</span>` : ''
      classes.push('f-view')
  }
  const isPressed = place.live && value(node.block, 'selectable') === 'true'
  return isPressed ? `<button type="button"${keyed(node, place)} data-press="${escaped(node.id)}"${attrs(classes, css)}>${content}</button>` : `<div${keyed(node, place)}${attrs(classes, css)}>${content}</div>`
}

/** The root of a frame's tree laid out as its classes ask, with its own padding over that of the card. */
export function root(tree: Tree, place: Place, padding: Look['padding'], room?: number): string {
  const written = resolved(tree.style, place.active)
  const look = { ...written, padding: { ...padding, ...written.padding } }
  if (look.hidden) return ''
  const css = [...arranged(look), ...own(look, place), 'position:relative', 'width:100%', 'height:100%']
  return `<div${attrs(['f-root', ...words(look)], css)}>${tree.children.map((key) => part(tree, tree.nodes.get(key)!, place, look.arrangement ?? 'column', room)).join('')}</div>`
}
