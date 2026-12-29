import { type Block, id as idOf, value } from '../../frame/blocks.ts'
import { SIZES, type Size } from '../../frame/html/card.ts'
import { escaped } from '../../frame/html/escaped.ts'
import { endOf } from '../../frame/html/list.ts'
import { icon, toneColour } from '../../frame/html/words.ts'
import { face } from '../board/board.ts'
import type { Spot } from '../board/spot.ts'
import type { Drawn } from '../remote-spots.ts'

/** What a search shows: the spots whose name holds the text, each as its card, and what each spot that looks found, once it has answered. */
export interface Results {
  query: string
  named: { spot: Spot; size: Size; face: Drawn }[]
  asked: { spot: Spot; found?: Drawn; isWhole: boolean }[]
  /** The key of the result that Return opens. */
  chosen?: string
  now: number
}

/** A result as a card of its own: what its press does, what it shows, and whether it has actions. */
interface Result {
  key: string
  press?: string
  size?: Size
  card: string
  from?: string
  more?: string
}

/** How many items of a spot show before a person asks for all. */
const FEW = 5

/** The size of the result that stands for a spot: two rows high when its card is. */
export const sizeOf = (size: Size): Size => (SIZES[size][1] > 1 ? 'large' : 'strip')

const strip = (picture: string, title: string, detail: string, end = '') =>
  `<div class="f-surface f-card f-undrawn f-undrawn-row">${picture}<span class="f-words"><span class="f-title f-truncate">${escaped(title)}</span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span>${end ? `<span class="f-grow"></span>${end}` : ''}</div>`

const glyph = (name: string, tone?: string) => `<span class="w-glyph">${icon(name, 'f-glyph')}${tone ? `<i class="f-tone-dot" style="background:${tone}"></i>` : ''}</span>`

function itemOf(spot: Spot, block: Block, hasActions: boolean): Result {
  const [name, title] = [idOf(block), value(block, 'title') ?? idOf(block)]
  const tone = toneColour(value(block, 'tone') ?? value(block, 'color'))
  return {
    key: `found:${spot.id}:${name}`, from: spot.id, press: value(block, 'selectable') === 'false' ? undefined : `data-press="${escaped(name)}"`,
    card: strip(glyph(value(block, 'icon') ?? spot.icon, tone), title, value(block, 'detail') ?? spot.title, endOf(block)), more: hasActions ? name : undefined,
  }
}

function answered({ spot, found, isWhole }: Results['asked'][number], isDone: boolean): Result[] {
  const say = (detail: string) => [{ key: `found:${spot.id}`, card: strip(glyph(spot.icon), spot.title, detail) }]
  if (!found) return say('Searching…')
  if (found.error !== undefined) return say(found.error)
  const items = (found.frame?.tree.rows ?? []).map(({ block }) => block)
  if (!items.length) return isDone ? [] : say('Nothing found')
  const shown = isWhole ? items : items.slice(0, FEW)
  const rest = shown.length < items.length ? [{ key: `rest:${spot.id}`, press: `data-whole="${escaped(spot.id)}"`, card: strip(glyph(spot.icon), `Show all ${items.length}`, spot.title) }] : []
  return [...shown.map((block) => itemOf(spot, block, (found.frame?.menu.ofItem(block).length ?? 0) > 0)), ...rest]
}

/** Every result, from the first to the last: the spots by name, then what each spot found, in the order of the board. */
function all({ named, asked, now }: Results): Result[] {
  const isDone = asked.every(({ found }) => found)
  const spots = named.map(({ spot, size, face: { frame, error } }) => ({ key: `spot:${spot.id}`, press: `data-open="${escaped(spot.id)}"`, size, card: face(spot, size, { frame: frame?.at(now), error }) }))
  return [...spots, ...asked.flatMap((one) => answered(one, isDone))]
}

/** The keys of the results that a person can open, in their order. */
export const keysOf = (results: Results): string[] => all(results).filter(({ press }) => press).map(({ key }) => key)

/** The results in place of the board, each as a card as wide as the search. */
export function results(state: Results, open?: string): string {
  const drawn = all(state).map(({ key, press, size, card, from, more }) => {
    const inside = press ? `<button type="button" class="w-face" tabindex="-1" ${press}>${card}</button>` : card
    const actions = more === undefined ? '' : `<button type="button" class="w-more" tabindex="-1" data-more="${escaped(more)}" aria-label="Actions">${icon('ellipsis')}</button>`
    const marks = `${key === state.chosen ? ' w-chosen' : ''}${key === open ? ' w-out' : ''}${size === 'large' ? ' w-tall' : ''}${press || from ? '' : ' w-says'}`
    return `<div class="w-result${marks}" data-key="${escaped(key)}"${from ? ` data-found="${escaped(from)}"` : ''} role="listitem">${inside}${actions}</div>`
  })
  return `<div class="w-results" data-key="results" role="list" aria-label="Results">${drawn.join('') || `<p class="w-empty" data-key="none">Nothing found for “${escaped(state.query)}”</p>`}</div>`
}
