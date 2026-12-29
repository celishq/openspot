import { escaped } from '../../frame/html/escaped.ts'
import { icon } from '../../frame/html/words.ts'
import type { State } from '../view.ts'

/** The name that `[members]` of server.toml takes for `name`. */
export const memberOf = (name: string) => name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'me'

/** The line of server.toml that makes the person a member. */
export const lineOf = ({ name, npub = '' }: Pick<State, 'name' | 'npub'>) => `${memberOf(name)} = "${npub}"`

/** The whole of `text` under its `label`, over the button `press` that copies it. */
export const copied = (label: string, text: string, press: string) =>
  `<div class="w-field"><span class="w-label">${label}</span><pre class="w-code">${escaped(text)}</pre></div><button type="button" class="w-button f-strong" data-copy="${escaped(text)}">${press}</button>`

const link = (act: string, label: string) => `<button type="button" class="w-button" data-act="${act}">${label}</button>`
const failed = (error?: string) => (error ? `<p class="w-error" role="alert">${escaped(error)}</p>` : '')

/** The sheet of the door, under the mark `picture` and the title. */
const sheet = (key: string, picture: string, title: string, inside: string) =>
  `<main class="w-door" data-key="${key}"><section class="f-surface w-about"><span class="w-mark">${icon(picture)}</span><h1>${escaped(title)}</h1>${inside}</section></main>`

/** The door: the sign-in, or the name that a new person joins with. */
export function signIn({ host, screen, isBusy, name, error }: State): string {
  const main = (type: string, label: string) => `<button ${type} class="w-button f-strong"${isBusy ? ' disabled' : ''}>${isBusy ? 'Waiting for your passkey…' : label}</button>`
  if (screen === 'join') {
    return sheet('join', 'person', `Join ${host}`, `<p class="f-secondary">Your passkey is how this server knows you. There is no password.</p><form class="w-form" data-act="join"><label class="w-field"><span class="w-label">Your name</span><input class="f-field w-text" data-name name="name" required autocomplete="name" value="${escaped(name)}"></label>${failed(error)}${main('type="submit"', 'Make a passkey')}</form>${link('door', 'I have a passkey')}`)
  }
  return sheet('sign-in', 'key', host, `<p class="f-secondary">Sign in to use the spots of your team.</p>${failed(error)}${main('type="button" data-act="sign-in"', 'Sign in with a passkey')}${link('new', "I'm new here")}`)
}

/** The wait of a person who may run no spot yet: a member whom no role names, or a stranger, with the line that adds them. */
export function waiting(state: State): string {
  const { host, member, error } = state
  const [title, says] = member === undefined
    ? [`Almost in ${host}`, `<p class="f-secondary">Send this line to the person who runs the server. They add it under [members] of server.toml, and give your name a role.</p>${copied('Your line', lineOf(state), 'Copy the line')}`]
    : [`Hello ${member}`, '<p class="f-secondary">This server knows you, but no role gives you a spot yet. Ask the person who runs it to add your name to a role.</p>']
  return sheet('waiting', 'hourglass', title, `${failed(error)}${says}${link('again', "I've been added")}${link('sign-in', 'Use another passkey')}`)
}
