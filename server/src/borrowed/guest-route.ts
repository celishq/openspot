/** What starts the route to a sheet of another spot. */
const GUEST = '~'

/** The route to the sheet `inner` of the spot called `name`, on the sheets of another; one that leads to another spot already stays. */
export const guestRoute = (name: string, inner: string) => (inner.startsWith(GUEST) ? inner : `${GUEST}${name}/${inner}`)

/** The spot and its sheet that the route `text` names, when that is one of another spot. */
export function guestOf(text: string): { name: string; route: string } | undefined {
  const at = text.indexOf('/')
  return text.startsWith(GUEST) && at > 1 ? { name: text.slice(1, at), route: text.slice(at + 1) } : undefined
}

/** `text` without its percent signs, or as it is when they say nothing. */
export function decoded(text: string): string {
  try {
    return decodeURIComponent(text)
  } catch {
    return text
  }
}
