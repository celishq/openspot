/** What stands between the parts of a route: one that a key never holds, since its own is encoded. */
const PART = '/'

/** What starts a route to an entity on the sheets of another spot. */
const GUEST = '~'

/** A sheet of an entity: the key of the one that it's about, and the spot whose sheet `inner` it shows in place of its page. */
export interface EntityRoute {
  key: string
  owner?: string
  inner: string
}

function decoded(text: string): string {
  try {
    return decodeURIComponent(text)
  } catch {
    return text
  }
}

/** The route to the page of the one with `key`, or to the sheet `inner` of the spot `owner` there. */
export const routeTo = (key: string, owner?: string, inner = '') => [encodeURIComponent(key), ...(owner === undefined ? [] : [owner, inner])].join(PART)

/** The sheet that the route `text` names. */
export function routeOf(text: string): EntityRoute {
  const [key, owner, ...rest] = text.split(PART)
  return { key: decoded(key), owner, inner: rest.join(PART) }
}

/** The route to the sheet `route` of the entity called `name`, on the sheets of another spot. */
export const guestRoute = (name: string, route: string) => `${GUEST}${name}${PART}${route}`

/** The entity and its sheet that the route `text` of another spot names, when it does. */
export function guestOf(text: string): { name: string; route: string } | undefined {
  const at = text.indexOf(PART)
  return text.startsWith(GUEST) && at > 1 ? { name: text.slice(1, at), route: text.slice(at + 1) } : undefined
}
