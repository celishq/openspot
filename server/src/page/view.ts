import { type Block, value } from '../frame/blocks.ts'
import { icon } from '../frame/html/words.ts'
import { escaped } from '../frame/html/escaped.ts'
import { form, sheet } from '../frame/html/sheet.ts'
import type { Frame } from '../frame/frame.ts'
import { board, type BoardState, edit } from './board/board.ts'
import { keys } from './keys.ts'
import { results, type Results } from './search/results.ts'

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export interface Sheet {
  id: number
  route: string
  title?: string
  frame?: Frame
  item?: Block
  query: string
  typed: Record<string, string[]>
  error?: string
  /** How many times it was asked for, so a late answer never takes the place of a newer one. */
  asks: number
}

/** A press of the menu: what its line says, and the block or the action it runs. */
export type Entry = { label: string; icon?: string; isBad: boolean }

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
  isShowingKeys: boolean
  /** The id, the title and the icon of the open spot. */
  spot?: { id: string; title: string; icon: string }
  sheets: Sheet[]
  menu?: { entries: Entry[]; right: number; top: number }
  hasActions: boolean
  searches: boolean
  isBusy: boolean
  /** What the open spot says while its action runs. */
  waits?: string
  toast?: Toast
  npub?: string
  name: string
  error?: string
  now: number
}

const button = (act: string, label: string, name: string, classes = 'w-tool') => `<button type="button" class="${classes}" data-act="${act}" aria-label="${escaped(label)}" title="${escaped(label)}">${icon(name)}</button>`

/** The name that `[members]` of server.toml takes for `name`. */
export const memberOf = (name: string) => name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'me'

function signIn({ host, screen, isBusy, name, error }: State): string {
  const why = error ? `<p class="w-error" role="alert">${escaped(error)}</p>` : ''
  const off = isBusy ? ' disabled' : ''
  const head = `<h1>${escaped(host)}</h1>`
  if (screen === 'join') {
    return `<main class="w-door" data-key="join">${head}<p class="f-secondary">Your passkey is how this server knows you. There is no password.</p><form class="w-form" data-act="join"><label class="w-field"><span class="w-label">Your name</span><input class="f-field w-text" data-name name="name" required autocomplete="name" value="${escaped(name)}"></label>${why}<button class="w-button f-strong" type="submit"${off}>Make a passkey</button></form><button type="button" class="w-link" data-act="have">I have a passkey</button></main>`
  }
  return `<main class="w-door" data-key="sign-in">${head}<p class="f-secondary">Sign in to use the spots of your team.</p>${why}<button type="button" class="w-button f-strong" data-act="sign-in"${off}>Sign in with a passkey</button><button type="button" class="w-link" data-act="new">I'm new here</button></main>`
}

function waiting({ host, npub = '', name }: State): string {
  const line = `${memberOf(name)} = "${npub}"`
  return `<main class="w-door" data-key="waiting"><h1>${escaped(host)}</h1><p>You're signed in, but no spot is open to you yet.</p><p class="f-secondary">Send this line to the person who runs the server. They add it under [members] of server.toml, and give your name a role.</p><pre class="w-code">${escaped(line)}</pre><button type="button" class="w-button f-strong" data-act="copy" data-copy="${escaped(line)}">Copy the line</button><button type="button" class="w-link" data-act="again">I've been added</button></main>`
}

/** The bar over the board: whose server it is, and the search of every spot, and the presses for the board and for the person. */
function bar({ host, npub, board: shown, query }: State): string {
  const press = (act: string, label: string) => `<button type="button" class="f-chip-button" data-act="${act}">${label}</button>`
  return `<header class="w-bar"><b class="f-truncate">${escaped(host)}</b><input type="search" class="f-field w-text w-find" data-find aria-label="Search every spot" placeholder="Search" value="${escaped(query)}" autocomplete="off" autocapitalize="off" spellcheck="false"><span class="w-tools">${shown?.isEditing ? '' : press('edit', 'Edit')}${npub ? press('sign-out', 'Sign out') : press('door', 'Sign in')}</span></header>`
}

/** The sheet of the open spot, over the board. */
function open(state: State): string {
  const { sheets, isBusy, waits, hasActions, searches, now, spot } = state
  const shown = sheets.at(-1)
  if (!shown || !spot) return ''
  const frame = shown.frame?.at(now)
  const head = frame?.tree.root
  const isForm = frame?.isForm === true
  const title = (head && value(head, 'title')) ?? shown.title ?? spot.title
  const detail = head && value(head, 'detail')
  const progress = Number(head && value(head, 'progress'))
  const search = searches && !isForm ? `<input type="search" class="f-field w-text w-search" data-search aria-label="Search" placeholder="Search" value="${escaped(shown.query)}" autocomplete="off">` : ''
  const body = frame === undefined ? (shown.error ? `<p class="w-error" role="alert">${escaped(shown.error)}</p>` : '<p class="w-empty">Loading…</p>')
    : isForm ? form(frame, shown.typed, shown.error) : sheet(frame, shown.query)
  const lead = sheets.length > 1 ? button('back', 'Back', 'chevron.left') : `<span class="w-tool">${icon((head && value(head, 'icon')) ?? spot.icon)}</span>`
  return `<div class="w-over" data-key="over"><div class="w-shade" data-act="spots"></div><main class="f-surface w-sheet" data-key="sheet:${shown.id}" aria-label="${escaped(title)}"${isBusy ? ' aria-busy="true"' : ''}><header class="w-head">${lead}<span class="f-words"><h1 class="f-title f-truncate">${escaped(title)}</h1>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span><span class="f-grow"></span>${waits ? `<span class="w-busy" data-key="busy" role="status">${escaped(waits)}</span>` : ''}${hasActions && !isForm ? button('actions', 'Actions', 'ellipsis') : ''}${button('spots', 'Close', 'xmark')}</header>${progress > 0 && progress <= 1 ? `<span class="f-bar w-progress"><i style="left:0;width:${progress * 100}%;background:var(--f-accent)"></i></span>` : ''}${search}<div class="w-body">${body}</div></main></div>`
}

/** The board under its bar, the list that edits it, and the open spot over both. */
function spots(state: State): string {
  const { board: shown, sheets, results: found, isShowingKeys } = state
  if (!shown) return ''
  return `<div class="w-app${shown.isEditing ? ' w-editing' : ''}${sheets.length || isShowingKeys ? ' w-has-spot' : ''}" data-key="app"><div class="w-behind"${sheets.length || isShowingKeys ? ' inert' : ''}>${bar(state)}<div class="w-stage">${found ? results(found) : board(shown)}</div></div>${shown.isEditing ? edit(shown) : ''}${open(state)}${isShowingKeys ? keys() : ''}</div>`
}

const toast = ({ id: key, words, isBad, link, waits }: Toast) =>
  `<div class="w-toast${isBad ? ' w-bad' : ''}" data-key="toast:${key}" role="${isBad ? 'alert' : 'status'}"><span>${escaped(words)}</span>${link && /^https?:/.test(link) ? `<a href="${escaped(link)}" target="_blank" rel="noreferrer">Open</a>` : ''}${waits ? `<button type="button" class="w-link" data-act="undo">Undo</button><i class="w-wait" style="animation-duration:${waits}ms"></i>` : ''}</div>`

const menu = ({ entries, right, top }: NonNullable<State['menu']>) =>
  `<div class="w-menu" role="menu" data-key="menu" style="right:${right}px;top:${top}px">${entries.map((entry, index) => `<button type="button" role="menuitem" data-entry="${index}"${entry.isBad ? ' class="w-bad"' : ''}>${icon(entry.icon)}<span>${escaped(entry.label)}</span></button>`).join('')}</div>`

const SCREENS: Record<Screen, (state: State) => string> = {
  loading: () => '<main class="w-door" data-key="loading"></main>',
  'sign-in': signIn,
  join: signIn,
  waiting,
  spots,
}

/** The whole page that shows `state`. */
export const page = (state: State) => `${SCREENS[state.screen](state)}${state.menu ? menu(state.menu) : ''}${state.toast ? toast(state.toast) : ''}`
