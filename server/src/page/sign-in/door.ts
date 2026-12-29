import { escaped } from '../../frame/html/escaped.ts'
import type { State } from '../view.ts'

/** The name that `[members]` of server.toml takes for `name`. */
export const memberOf = (name: string) => name.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'me'

/** The door: the sign-in, or the name that a new person joins with. */
export function signIn({ host, screen, isBusy, name, error }: State): string {
  const why = error ? `<p class="w-error" role="alert">${escaped(error)}</p>` : ''
  const off = isBusy ? ' disabled' : ''
  const head = `<h1>${escaped(host)}</h1>`
  if (screen === 'join') {
    return `<main class="w-door" data-key="join">${head}<p class="f-secondary">Your passkey is how this server knows you. There is no password.</p><form class="w-form" data-act="join"><label class="w-field"><span class="w-label">Your name</span><input class="f-field w-text" data-name name="name" required autocomplete="name" value="${escaped(name)}"></label>${why}<button class="w-button f-strong" type="submit"${off}>Make a passkey</button></form><button type="button" class="w-link" data-act="have">I have a passkey</button></main>`
  }
  return `<main class="w-door" data-key="sign-in">${head}<p class="f-secondary">Sign in to use the spots of your team.</p>${why}<button type="button" class="w-button f-strong" data-act="sign-in"${off}>Sign in with a passkey</button><button type="button" class="w-link" data-act="new">I'm new here</button></main>`
}

/** The wait of a person whom the server doesn't know yet, with the line that adds them. */
export function waiting({ host, npub = '', name }: State): string {
  const line = `${memberOf(name)} = "${npub}"`
  return `<main class="w-door" data-key="waiting"><h1>${escaped(host)}</h1><p>You're signed in, but no spot is open to you yet.</p><p class="f-secondary">Send this line to the person who runs the server. They add it under [members] of server.toml, and give your name a role.</p><pre class="w-code">${escaped(line)}</pre><button type="button" class="w-button f-strong" data-act="copy" data-copy="${escaped(line)}">Copy the line</button><button type="button" class="w-link" data-act="again">I've been added</button></main>`
}
