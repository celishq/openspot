import { escaped } from '../../frame/html/escaped.ts'
import type { State } from '../view.ts'
import { copied, lineOf } from './door.ts'

/** The sheet that says who the server takes a person for, and which key their passkey makes. */
export function person(state: State): string {
  const { member, npub = '', name } = state
  const line = lineOf(state)
  const says = member === undefined
    ? `<h2>${escaped(name || 'You')}</h2><p class="f-secondary">This server doesn't know your key yet, so you see only what is open to anyone. Send this line to the person who runs it.</p>${copied('Your line', line, 'Copy the line')}`
    : `<h2>${escaped(member)}</h2><p class="f-secondary">The server checked your passkey, and knows you by this name.</p>${copied('Your key', npub, 'Copy the key')}<p class="f-secondary w-help">The key is public, so you can share it. It must be the one beside your name in server.toml.</p>`
  return `<div class="w-over" data-key="person"><div class="w-shade" data-act="close-over"></div><section class="f-surface w-about w-person" role="dialog" aria-label="Who you are">${says}<button type="button" class="w-button" data-act="sign-out">Sign out</button></section></div>`
}
