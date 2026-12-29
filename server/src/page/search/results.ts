import type { Frame } from '../../frame/frame.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { list } from '../../frame/html/list.ts'
import { icon } from '../../frame/html/words.ts'
import type { Spot } from '../board/spot.ts'

/** What one spot found: its rows, or why it could not look. */
export type Found = { frame?: Frame; error?: string }

/** What a search shows: the spots whose name holds the text, and what each spot that looks found, once it has answered. */
export interface Results {
  query: string
  named: Spot[]
  asked: { spot: Spot; found?: Found; isWhole: boolean }[]
}

/** How many rows of a spot show before a person asks for all. */
const FEW = 5

const titled = (name: string, title: string, inside: string, from = '') => `<section data-key="found:${escaped(name)}"${from}><h2 class="f-section">${escaped(title)}</h2>${inside}</section>`

function named(spots: Spot[]): string {
  if (!spots.length) return ''
  const rows = spots.map(({ id, title, icon: name }) => `<div class="f-row w-row" role="listitem" data-key="spot:${escaped(id)}"><button type="button" class="w-press" data-open="${escaped(id)}"><span class="f-row-icon">${icon(name)}</span><span class="f-title f-truncate">${escaped(title)}</span></button></div>`)
  return titled('', 'Spots', `<div class="f-rows" role="list">${rows.join('')}</div>`)
}

function answered({ spot: { id, title }, found, isWhole }: Results['asked'][number], isDone: boolean): string {
  const from = ` data-found="${escaped(id)}"`
  if (!found) return titled(id, title, '<p class="w-seeks">Searching…</p>', from)
  if (found.error !== undefined) return titled(id, title, `<p class="w-error">${escaped(found.error)}</p>`, from)
  const { rows = [] } = found.frame?.tree ?? {}
  if (!rows.length) return isDone ? '' : titled(id, title, '<p class="f-secondary">Nothing found</p>', from)
  const shown = isWhole ? rows : rows.slice(0, FEW)
  const rest = shown.length < rows.length ? `<button type="button" class="w-link" data-whole="${escaped(id)}">Show all ${rows.length}</button>` : ''
  return titled(id, `${title} (${rows.length})`, list(shown, { query: '', menuOf: found.frame?.menu.ofItem ?? (() => []) }) + rest, from)
}

/** The results in place of the board, in its order; a spot that found nothing leaves once every spot has answered. */
export function results({ query, named: spots, asked }: Results): string {
  const isDone = asked.every(({ found }) => found)
  const groups = named(spots) + asked.map((one) => answered(one, isDone)).join('')
  return `<div class="f-surface w-found" data-key="found" role="region" aria-label="Results">${groups || `<p class="w-empty">Nothing found for “${escaped(query)}”</p>`}</div>`
}
