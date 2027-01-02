import { value } from '../../frame/blocks.ts'
import { card, cardRadius, glyphCard, type Size } from '../../frame/html/card.ts'
import { px } from '../../frame/html/css.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { icon } from '../../frame/html/words.ts'
import { drawsOn } from '../../frame/tree.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import type { Drawn } from '../remote-spots.ts'
import { type Cell, type Grid, heightOf, type Placement } from './grid.ts'
import { type Held, pulled } from './held.ts'

/** A list that stands beside the board: every spot, or the wallpapers. */
export type Side = 'edit' | 'wallpapers'

/** All that the board shows. */
export interface BoardState {
  spots: RemoteSpot[]
  faces: Record<string, Drawn>
  grid: Grid
  /** How big the board is drawn, 1 for its own size and less where that has no room. */
  zoom: number
  /** How many rows show, of cards and of the room under them. */
  rows: number
  placed: Placement[]
  held?: Held
  /** The card that the arrows are on, which Return opens. */
  chosen?: string
  isArranging: boolean
  side?: Side
  canUndo: boolean
  isChanged: boolean
  now: number
}

/** A card of `size`, as its spot draws it there, else its icon, its title and its detail. */
export function face(spot: RemoteSpot, size: Size, { frame, error }: Drawn): string {
  const head = frame?.tree.root
  const say = (key: string) => (head && value(head, key)) ?? undefined
  const isActive = say('active') === 'true'
  if (frame && drawsOn(frame.tree, size)) return card(frame.tree, size, isActive)
  return glyphCard({ icon: say('icon') ?? spot.icon, title: say('title') ?? spot.title, detail: error ?? say('detail') ?? spot.detail }, size, isActive)
}

/** The part of the rim at the corner of a card that a person pulls to resize it, from the 12th degree of its round to the 78th, as in the app; the corner of the card lies at 24 points of its area. */
function grip(radius: number): string {
  const at = (degrees: number) => [Math.cos, Math.sin].map((side) => (24 - radius + radius * side((degrees * Math.PI) / 180)).toFixed(2)).join(' ')
  return `<i class="w-grip" data-grip><svg viewBox="0 0 28 28" aria-hidden="true"><path d="M${at(12)}A${radius} ${radius} 0 0 1 ${at(78)}"/></svg></i>`
}

function cardOf(state: BoardState, spot: RemoteSpot, placement: Placement, isOut: boolean): string {
  const { held, isArranging, now, faces, grid } = state
  const isHeld = held?.id === spot.id
  const at = isHeld && !held.isResize ? held.from : placement
  const { width, height } = grid.sizeOf(placement.size)
  const { x, y } = grid.cornerOf(at)
  const own = { frame: faces[spot.id]?.frame?.at(now), error: faces[spot.id]?.error }
  const words = [spot.title, own.error ?? (own.frame?.tree.root && value(own.frame.tree.root, 'detail')) ?? spot.detail].filter(Boolean).join(', ')
  const look = { width: px(width), height: px(height), ...(isHeld ? pulled(held) : {}) }
  const tools = isArranging ? `<button type="button" class="w-off" data-hide="${escaped(spot.id)}" aria-label="Hide ${escaped(spot.title)}">${icon('minus')}</button>${spot.sizes.length > 1 ? grip(cardRadius(placement.size)) : ''}` : ''
  return `<div class="w-card${isHeld ? ` w-held${held.isResize ? ' w-pulled' : ''}` : ''}${state.chosen === spot.id ? ' w-chosen' : ''}${isOut ? ' w-out' : ''}${grid.isStretched ? ' w-stretched' : ''}${own.error ? ' w-failed' : ''}${faces[spot.id] ? '' : ' w-quiet'}" data-key="card:${escaped(spot.id)}" data-card="${escaped(spot.id)}" style="left:${px(x)};top:${px(y)};--w-radius:${px(cardRadius(placement.size))};${Object.entries(look).map(([name, says]) => `${name}:${says}`).join(';')}"><button type="button" class="w-face" tabindex="-1" data-open="${escaped(spot.id)}" aria-label="${escaped(words)}" title="${escaped(own.error ?? spot.title)}">${face(spot, placement.size, own)}</button>${tools}</div>`
}

/** What lies under the cards while the person arranges them, as in the app: each free cell, and the place that a moved card takes when they let go. */
function places({ held, placed, grid, rows }: BoardState): string {
  const place = (name: string, key: string, at: Cell, size: Size) => {
    const { width, height } = grid.sizeOf(size)
    const { x, y } = grid.cornerOf(at)
    return `<i class="${name}" data-key="${key}" style="left:${px(x)};top:${px(y)};width:${px(width)};height:${px(height)};border-radius:${px(cardRadius(size))}"></i>`
  }
  const landing = held && !held.isResize ? placed.find(({ id }) => id === held.id) : undefined
  return grid.freeCells(rows, placed).map((cell) => place('w-free', `free:${cell.row}:${cell.column}`, cell, 'small')).join('') + (landing ? place('w-landing', 'landing', landing, landing.size) : '')
}

/** The cards of the board but the one that is `open`, which is a sheet now; while the person arranges them, over the free cells and the place that a moved card takes. */
export function board(state: BoardState, open?: string): string {
  const { spots, placed, grid, zoom, rows, isArranging } = state
  if (!placed.length) return '<p class="w-empty" data-key="board">Every spot is hidden. Search for Edit Board to show one.</p>'
  const cards = spots.flatMap((spot) => {
    const at = placed.find(({ id }) => id === spot.id)
    return at ? [cardOf(state, spot, at, open === `card:${spot.id}`)] : []
  })
  const [width, height] = [grid.width, heightOf(rows)]
  return `<div class="w-board${isArranging ? ' w-arranging' : ''}" data-key="board" style="width:${px(width * zoom)};height:${px(height * zoom)}"><div class="w-cards" style="transform:scale(${Math.round(zoom * 1000) / 1000})">${isArranging ? places(state) : ''}${cards.join('')}</div></div>`
}

/** The list of every spot, those on the board and those hidden, each with the press that moves it to the other. */
export function edit({ spots, placed, canUndo, isChanged }: BoardState): string {
  const isShown = ({ id }: RemoteSpot) => placed.some((one) => one.id === id)
  const row = (spot: RemoteSpot, does: 'hide' | 'show') => `<div class="f-row" role="listitem" data-key="edit:${escaped(spot.id)}"><span class="f-row-icon">${icon(spot.icon)}</span><span class="f-title f-truncate">${escaped(spot.title)}</span><span class="f-grow"></span><button type="button" class="f-chip-button" data-${does}="${escaped(spot.id)}" aria-label="${does === 'hide' ? 'Hide' : 'Show'} ${escaped(spot.title)}">${does === 'hide' ? 'Hide' : 'Show'}</button></div>`
  const [on, off] = [spots.filter(isShown), spots.filter((spot) => !isShown(spot))]
  const group = (title: string, of: RemoteSpot[], does: 'hide' | 'show') => (of.length ? `${off.length && on.length ? `<h3 class="f-section" data-key="title:${does}">${title} (${of.length})</h3>` : ''}${of.map((spot) => row(spot, does)).join('')}` : '')
  const press = (act: string, label: string, isOn: boolean) => `<button type="button" class="w-button" data-act="${act}"${isOn ? '' : ' disabled'}>${label}</button>`
  return `<aside class="f-surface w-side w-edit" data-key="edit" aria-label="Edit the board"><header class="w-head"><h2 class="f-title">Edit the board</h2><span class="f-grow"></span><button type="button" class="f-chip-button" data-act="edit">Done</button></header><p class="f-secondary w-help">Drag a card to move it, or its corner to resize it. This browser keeps your board.<span class="w-hold"> Without this list, hold <span class="w-mod">⌘</span>.</span></p><div class="f-rows" role="list">${group('On the board', on, 'hide')}${group('Hidden', off, 'show')}</div><footer>${press('undo-board', 'Undo', canUndo)}${press('reset', 'Reset', isChanged)}</footer></aside>`
}
