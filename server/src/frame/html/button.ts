import { type Block, labelOf, value } from '../blocks.ts'
import type { Look } from '../style.ts'
import type { Node } from '../tree.ts'
import { attrs } from './css.ts'
import { escaped } from './escaped.ts'
import { icon, line } from './words.ts'

/** What a person sees of a shortcut that a browser lets a page take. */
const KEYS: Record<string, string> = { 'cmd+return': '⌘↩' }

/** The look of a control a part's fill or corner asks for: a tile, a chip, a strong button or a bare line. */
export function controlLook(look: Look): 'tile' | 'chip' | 'strong' | 'bare' | undefined {
  if (look.fill === 'accent') return 'strong'
  if (look.fill === 'tile') return 'tile'
  if (look.fill === 'transparent') return 'bare'
  return look.corner === 'full' ? 'chip' : undefined
}

/** The tone a part is filled with. */
export const toneOf = (look: Look) => (look.fill === 'good' || look.fill === 'warn' || look.fill === 'bad' ? look.fill : undefined)

/** Whether a button is a round icon: it has an icon, no words to show and a full corner. */
export const isRound = (block: Block, look: Look) => (value(block, 'title') === undefined || look.hidesWords) && look.corner === 'full' && value(block, 'icon') !== undefined

/** Whether a button is a bar across its room: it has a strong or a toned fill, or it grows with no look of its own. */
export function isFilled(node: Node, look: Look): boolean {
  if (node.kind !== 'button' || node.children.length || isRound(node.block, look)) return false
  return look.fill === 'accent' || toneOf(look) !== undefined || (controlLook(look) === undefined && node.style.base.grows === true)
}

/** A button: a round icon, a bar across its room or a chip of words, as the app draws it on a card. */
export function stillButton(node: Node, look: Look): string {
  const block = node.block
  const iconName = value(block, 'icon')
  const kind = controlLook(look)
  const label = labelOf(block)
  if (isRound(block, look)) return `<span class="f-round${kind === 'bare' ? ' f-bare' : ''}" title="${escaped(label)}">${icon(iconName)}</span>`
  if (isFilled(node, look)) {
    const tone = toneOf(look)
    return `<span class="f-filled${kind === 'strong' ? ' f-strong' : ''}"${tone ? ` style="background:var(--f-${tone});color:var(--f-on-tone)"` : ''}>${escaped(label)}</span>`
  }
  return `<span class="f-center"><span class="f-chip-button">${escaped(label)}</span></span>`
}

/** A button of a sheet or a form with `label` as its words, filled in a tone or plain. */
const wide = (label: string, more: string, classes: string[] = [], css: string[] = []) => `<button type="button"${more}${attrs(['w-button', ...classes], css)}>${label}</button>`

const keyOf = (block: Block) => {
  const key = KEYS[value(block, 'shortcut') ?? '']
  return key ? `<kbd class="w-key" aria-hidden="true">${key}</kbd>` : ''
}

/** A button that a person can press, as a sheet of a web page draws it. */
export function liveButton(node: Node, look: Look): string {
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
