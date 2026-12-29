import { escaped } from '../frame/html/escaped.ts'
import { icon } from '../frame/html/words.ts'
import { type BoardState, board, edit } from './board/view.ts'
import { keys } from './keys.ts'
import type { MenuLine } from './menu.ts'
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
  menu?: { lines: MenuLine[]; right: number; top: number }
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

/** The bar over the board: whose server it is, and the search of every spot, and the presses for the board and for the person. */
function bar({ host, npub, member, board: shown, query }: State): string {
  const press = (act: string, label: string, inside: string) => `<button type="button" class="f-surface w-square" data-act="${act}" aria-label="${label}" title="${label}">${inside}</button>`
  const who = member === undefined ? press('person', 'Not a member yet', icon('person')) : press('person', `Signed in as ${escaped(member)}`, `<span class="w-initial">${escaped([...member][0])}</span>`)
  return `<header class="w-bar"><b class="f-truncate">${escaped(host)}</b><label class="f-surface w-seek"><span class="w-seek-icon">${icon('magnifyingglass')}</span><input type="search" class="w-find" data-find aria-label="Search every spot" placeholder="Search spots" value="${escaped(query)}" autocomplete="off" autocapitalize="off" spellcheck="false"></label><span class="w-tools">${shown?.isEditing ? '' : press('edit', 'Edit', icon('pencil'))}${npub ? who : press('door', 'Sign in', icon('person'))}</span></header>`
}

/** The board under its bar, the list that edits it, and the open spot over both. */
function spots(state: State): string {
  const { board: shown, spot, results: found, over } = state
  const isCovered = over || spot?.sheets.length
  const open = spot?.sheets.length ? state.origin : undefined
  if (!shown) return ''
  return `<div class="w-app${shown.isEditing ? ' w-editing' : ''}${isCovered && !state.isShutting ? ' w-has-spot' : ''}" data-key="app"><div class="w-behind"${isCovered ? ' inert' : ''}>${bar(state)}<div class="w-stage">${found ? results(found, open) : board(shown, open)}</div></div>${shown.isEditing ? edit(shown) : ''}${opened(state)}${over === 'keys' ? keys() : ''}${over === 'person' ? person(state) : ''}</div>`
}

const toast = ({ id: key, words, isBad, link, waits }: Toast) =>
  `<div class="w-toast${isBad ? ' w-bad' : ''}" data-key="toast:${key}" role="${isBad ? 'alert' : 'status'}"><span>${escaped(words)}</span>${link && /^https?:/.test(link) ? `<a href="${escaped(link)}" target="_blank" rel="noreferrer">Open</a>` : ''}${waits ? `<button type="button" class="w-link" data-act="undo">Undo</button><i class="w-wait" style="animation-duration:${waits}ms"></i>` : ''}</div>`

const menu = ({ lines, right, top }: NonNullable<State['menu']>) =>
  `<div class="w-menu" role="menu" data-key="menu" style="right:${right}px;top:${top}px">${lines.map((line, index) => `<button type="button" role="menuitem" data-entry="${index}"${line.isBad ? ' class="w-bad"' : ''}>${icon(line.icon)}<span>${escaped(line.label)}</span></button>`).join('')}</div>`

const SCREENS: Record<Screen, (state: State) => string> = {
  loading: () => '<main class="w-door" data-key="loading"></main>',
  'sign-in': signIn,
  join: signIn,
  waiting,
  spots,
}

/** The whole page that shows `state`. */
export const page = (state: State) => `${SCREENS[state.screen](state)}${state.menu ? menu(state.menu) : ''}${state.toast ? toast(state.toast) : ''}`
