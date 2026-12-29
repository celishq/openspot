import { value } from '../../frame/blocks.ts'
import { card, cardRadius, cardSize, glyphCard, type Size } from '../../frame/html/card.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { icon } from '../../frame/html/words.ts'
import { drawsOn } from '../../frame/tree.ts'
import { heightOf, type Placement, rowsOf, STEP, widthOf } from './grid.ts'
import type { Drawn } from '../remote-spots.ts'
import type { Spot } from './spot.ts'

/** The card that a person holds: where it lay when they took it, and how far they moved it, or its corner when it has the `sizes` to take. */
export type Held = { id: string; from: Placement; by: { x: number; y: number }; sizes?: Size[] }

/** All that the board shows. */
export interface BoardState {
  spots: Spot[]
  faces: Record<string, Drawn>
  columns: number
  /** How much bigger than its own size the board is drawn. */
  zoom: number
  placed: Placement[]
  held?: Held
  /** The card that the arrows are on, which Return opens. */
  chosen?: string
  isArranging: boolean
  isEditing: boolean
  canUndo: boolean
  isChanged: boolean
  now: number
}

const px = (points: number) => `${Math.round(points * 100) / 100}px`

/** How a held card looks between two places: moved by the pointer, or stretched to it, from the smallest to the largest of its sizes. */
export function pulled({ from, by, sizes }: Held): Record<string, string> {
  if (!sizes) return { transform: `translate(${px(by.x)},${px(by.y)})` }
  const choices = sizes.map(cardSize)
  const own = cardSize(from.size)
  const side = (name: 'width' | 'height', far: number) => {
    const all = choices.map((each) => each[name])
    return px(Math.min(Math.max(own[name] + far, Math.min(...all)), Math.max(...all)))
  }
  return { width: side('width', by.x), height: side('height', by.y) }
}

/** A card of `size`, as its spot draws it there, else its icon, its title and its detail. */
export function face(spot: Spot, size: Size, { frame, error }: Drawn): string {
  const head = frame?.tree.root
  const say = (key: string) => (head && value(head, key)) ?? undefined
  const isActive = say('active') === 'true'
  if (frame && drawsOn(frame.tree, size)) return card(frame.tree, size, isActive)
  return glyphCard({ icon: say('icon') ?? spot.icon, title: say('title') ?? spot.title, detail: error ?? say('detail') ?? spot.detail }, size, isActive)
}

function cardOf(state: BoardState, spot: Spot, placement: Placement, isOut: boolean): string {
  const { held, isArranging, now, faces } = state
  const isHeld = held?.id === spot.id
  const at = isHeld ? held.from : placement
  const { width, height } = cardSize(placement.size)
  const own = { frame: faces[spot.id]?.frame?.at(now), error: faces[spot.id]?.error }
  const words = [spot.title, own.error ?? (own.frame?.tree.root && value(own.frame.tree.root, 'detail')) ?? spot.detail].filter(Boolean).join(', ')
  const look = { width: px(width), height: px(height), ...(isHeld ? pulled(held) : {}) }
  const tools = isArranging ? `<button type="button" class="w-off" data-hide="${escaped(spot.id)}" aria-label="Hide ${escaped(spot.title)}">${icon('minus')}</button>${spot.sizes.length > 1 ? `<i class="w-grip" data-grip></i>` : ''}` : ''
  return `<div class="w-card${isHeld ? ` w-held${held.sizes ? ' w-pulled' : ''}` : ''}${state.chosen === spot.id ? ' w-chosen' : ''}${isOut ? ' w-out' : ''}${own.error ? ' w-failed' : ''}${faces[spot.id] ? '' : ' w-quiet'}" data-key="card:${escaped(spot.id)}" data-card="${escaped(spot.id)}" style="left:${px(at.column * STEP.x)};top:${px(at.row * STEP.y)};--w-radius:${px(cardRadius(placement.size))};${Object.entries(look).map(([name, says]) => `${name}:${says}`).join(';')}"><button type="button" class="w-face" tabindex="-1" data-open="${escaped(spot.id)}" aria-label="${escaped(words)}" title="${escaped(own.error ?? spot.title)}">${face(spot, placement.size, own)}</button>${tools}</div>`
}

/** The place that the held card takes when the person lets go. */
function slot({ held, placed }: BoardState): string {
  const at = held && placed.find(({ id }) => id === held.id)
  if (!at) return ''
  const { width, height } = cardSize(at.size)
  return `<i class="w-slot" data-key="slot" style="left:${px(at.column * STEP.x)};top:${px(at.row * STEP.y)};width:${px(width)};height:${px(height)};border-radius:${px(cardRadius(at.size))}"></i>`
}

/** The cards of the board but the one that is `open`, which is a sheet now; while the person arranges them, with a free row under the last. */
export function board(state: BoardState, open?: string): string {
  const { spots, placed, columns, zoom, isArranging } = state
  if (!placed.length) return '<p class="w-empty" data-key="board">Every spot is hidden. Press Edit to show one.</p>'
  const rows = rowsOf(placed) + (isArranging ? 1 : 0)
  const cards = spots.flatMap((spot) => {
    const at = placed.find(({ id }) => id === spot.id)
    return at ? [cardOf(state, spot, at, open === `card:${spot.id}`)] : []
  })
  const [width, height] = [widthOf(columns), heightOf(rows)]
  return `<div class="w-board${isArranging ? ' w-arranging' : ''}" data-key="board" style="width:${px(width * zoom)};height:${px(height * zoom)}"><div class="w-cards" style="transform:scale(${Math.round(zoom * 1000) / 1000})">${cards.join('')}${slot(state)}</div></div>`
}

/** The list of every spot, those on the board and those hidden, each with the press that moves it to the other. */
export function edit({ spots, placed, canUndo, isChanged }: BoardState): string {
  const isShown = ({ id }: Spot) => placed.some((one) => one.id === id)
  const row = (spot: Spot, does: 'hide' | 'show') => `<div class="f-row" role="listitem" data-key="edit:${escaped(spot.id)}"><span class="f-row-icon">${icon(spot.icon)}</span><span class="f-title f-truncate">${escaped(spot.title)}</span><span class="f-grow"></span><button type="button" class="f-chip-button" data-${does}="${escaped(spot.id)}" aria-label="${does === 'hide' ? 'Hide' : 'Show'} ${escaped(spot.title)}">${does === 'hide' ? 'Hide' : 'Show'}</button></div>`
  const [on, off] = [spots.filter(isShown), spots.filter((spot) => !isShown(spot))]
  const group = (title: string, of: Spot[], does: 'hide' | 'show') => (of.length ? `${off.length && on.length ? `<h3 class="f-section" data-key="title:${does}">${title} (${of.length})</h3>` : ''}${of.map((spot) => row(spot, does)).join('')}` : '')
  const press = (act: string, label: string, isOn: boolean) => `<button type="button" class="w-button" data-act="${act}"${isOn ? '' : ' disabled'}>${label}</button>`
  return `<aside class="f-surface w-edit" data-key="edit" aria-label="Edit the board"><header class="w-head"><h2 class="f-title">Edit the board</h2><span class="f-grow"></span><button type="button" class="f-chip-button" data-act="edit">Done</button></header><p class="f-secondary w-help">Drag a card to move it, or its corner to resize it. This browser keeps your board.<span class="w-hold"> Without Edit, hold <span class="w-mod">⌘</span>.</span></p><div class="f-rows" role="list">${group('On the board', on, 'hide')}${group('Hidden', off, 'show')}</div><footer>${press('undo-board', 'Undo', canUndo)}${press('reset', 'Reset', isChanged)}</footer></aside>`
}
