import { escaped } from '../frame/html/escaped.ts'
import { icon } from '../frame/html/words.ts'
import { keys } from './acts/keys.ts'
import { isSearched, linesFor, type MenuLine, missOf, calledOf } from './acts/menu-lines.ts'
import type { MenuPlace } from './acts/menu-place.ts'
import { type BoardState, board, edit } from './board/view.ts'
import { type Results, results } from './search/results.ts'
import { signIn, waiting } from './sign-in/door.ts'
import { person } from './sign-in/person.ts'
import { type OpenState, opened } from './spot/opened.ts'

/** What the page says at its foot: why something failed, what was done, or what is about to be, which can be undone. */
export type Toast = { id: number; words: string; isBad?: boolean; link?: string; waits?: number }

/** Which screen the page shows: nothing yet, one of the two at the door, the wait of a person with no role, or the spots. */
export type Screen = 'loading' | 'sign-in' | 'join' | 'waiting' | 'spots'

/** All that the page shows. */
export interface State {
  host: string
  screen: Screen
  board?: BoardState
  /** What a person typed in the search of the board, and what shows for it in place of the cards. */
  query: string
  results?: Results
  /** What lies over the board: the list of the keys, or who the person is. */
  over?: 'keys' | 'person'
  spot?: OpenState
  /** The key of the card or the result that the open spot came out of, and whether it goes back there now. */
  origin?: string
  isShutting: boolean
  /** Whether the window is as narrow as a phone's. */
  isPhone: boolean
  /** The lines of the menu, how wide it is and where it opens, what a person typed in its search, the line that Return runs there, the line that asks for its number in the place of the search, and the row that it acts on. */
  menu?: { lines: MenuLine[]; width: number; place: MenuPlace; query: string; at: number; asking?: MenuLine; row?: string }
  isBusy: boolean
  /** What the open spot says while its action runs. */
  waits?: string
  toast?: Toast
  /** The key of the person who is signed in, and the name that the server knows it by. */
  npub?: string
  member?: string
  /** The name that the person joined with in this browser. */
  name: string
  error?: string
  now: number
}

/** The search of every spot. */
const search = (query: string) => `<label class="f-surface w-seek"><span class="w-seek-icon">${icon('magnifyingglass')}</span><input type="search" class="w-find" data-find aria-label="Search every spot" placeholder="Search spots" value="${escaped(query)}" autocomplete="off" autocapitalize="off" spellcheck="false"></label>`

const nameOf = (host: string) => `<b class="f-truncate">${escaped(host)}</b>`

/** The presses for the board and for the person. */
function tools({ npub, member, board: shown }: State): string {
  const press = (act: string, label: string, inside: string) => `<button type="button" class="f-surface w-square" data-act="${act}" aria-label="${label}" title="${label}">${inside}</button>`
  const who = member === undefined ? press('person', 'Not a member yet', icon('person')) : press('person', `Signed in as ${escaped(member)}`, `<span class="w-initial">${escaped([...member][0])}</span>`)
  return `<span class="w-tools">${shown?.isEditing ? '' : press('edit', 'Edit', icon('pencil'))}${npub ? who : press('door', 'Sign in', icon('person'))}</span>`
}

/** The bar over the board; on a phone it has the search alone. */
const bar = (state: State) => `<header class="w-bar" data-key="bar">${state.isPhone ? search(state.query) : nameOf(state.host) + search(state.query) + tools(state)}</header>`

/** The rest of the bar on a phone, at the foot, where the thumb is; the list that edits the board takes its place. */
const foot = (state: State) => (state.isPhone && !state.board?.isEditing ? `<footer class="w-foot" data-key="foot">${nameOf(state.host)}${tools(state)}</footer>` : '')

/** The board under its bar, the list that edits it, and the open spot over both. */
function spots(state: State): string {
  const { board: shown, spot, results: found, over } = state
  const isCovered = over || spot?.sheets.length
  const open = spot?.sheets.length ? state.origin : undefined
  if (!shown) return ''
  return `<div class="w-app${shown.isEditing ? ' w-editing' : ''}${isCovered && !state.isShutting ? ' w-has-spot' : ''}" data-key="app"><div class="w-behind"${isCovered && !state.isShutting ? ' inert' : ''}>${bar(state)}<div class="w-stage">${found ? results(found, open) : board(shown, open)}</div>${foot(state)}</div>${shown.isEditing ? edit(shown) : ''}${opened(state)}${over === 'keys' ? keys() : ''}${over === 'person' ? person(state) : ''}</div>`
}

const toast = ({ id: key, words, isBad, link, waits }: Toast) =>
  `<div class="w-toast${isBad ? ' w-bad' : ''}" data-key="toast:${key}" role="${isBad ? 'alert' : 'status'}"><span>${escaped(words)}</span>${link && /^https?:/.test(link) ? `<a href="${escaped(link)}" target="_blank" rel="noreferrer">Open</a>` : ''}${waits ? `<button type="button" class="w-link" data-act="undo">Undo</button><i class="w-wait" style="animation-duration:${waits}ms"></i>` : ''}</div>`

function menu({ lines, width, place: { x, top, bottom, side }, query, at, asking }: NonNullable<State['menu']>): string {
  const isFound = isSearched(lines)
  const hasIcons = lines.some((line) => line.icon)
  const drawn = linesFor(lines, query, asking).map((line, index) => `<button type="button" role="menuitem" data-entry="${index}"${isFound ? ' tabindex="-1"' : ''} class="${[line.isBad ? 'w-bad' : '', isFound && index === at ? 'w-at' : ''].filter(Boolean).join(' ')}">${hasIcons ? `<i class="w-sign">${icon(line.icon)}</i>` : ''}<span class="w-entry-words">${escaped(line.label)}</span>${line.code ? `<kbd>${escaped(line.code)}</kbd>` : ''}</button>`)
  const none = drawn.length ? '' : `<p class="w-none">${escaped(missOf(query, asking))}</p>`
  const back = asking ? `<button type="button" class="w-unask" data-act="unask" tabindex="-1" aria-label="Back to the actions">${icon('chevron.left')}</button>` : ''
  const words = escaped(asking ? calledOf(asking) : 'Search actions')
  const field = isFound ? `<form data-act="entry-at"${asking ? ' class="w-asking"' : ''}>${back}<input type="search" class="w-ask" data-ask aria-label="${words}" placeholder="${words}"${asking ? ' inputmode="decimal"' : ''} value="${escaped(query)}" autocomplete="off"></form>` : ''
  const edge = bottom === undefined ? `top:${top}px;max-height:calc(100% - ${(top ?? 0) + 8}px)` : `bottom:${bottom}px;max-height:calc(100% - ${bottom + 8}px)`
  return `<div class="w-menu${bottom === undefined ? '' : ' w-above'}" role="menu" data-key="menu" style="left:${x}px;width:${width}px;${edge};transform-origin:${bottom === undefined ? 'top' : 'bottom'} ${side}">${field}<div class="w-entries">${drawn.join('')}${none}</div></div>`
}

const SCREENS: Record<Screen, (state: State) => string> = {
  loading: () => '<main class="w-door" data-key="loading"></main>',
  'sign-in': signIn,
  join: signIn,
  waiting,
  spots,
}

/** The whole page that shows `state`. */
export const page = (state: State) => `${SCREENS[state.screen](state)}${state.menu ? menu(state.menu) : ''}${state.toast ? toast(state.toast) : ''}`
