const keyOf = (node: Node) => (node instanceof Element ? node.getAttribute('data-key') : null)

/** Gives a control what its new attributes say it holds, when they changed, so what a person is typing stays. */
function set(from: Element, name: string, next: string | null): void {
  if (from instanceof HTMLInputElement) {
    if (name === 'value') from.value = next ?? ''
    if (name === 'checked') from.checked = next !== null
  }
  if (from instanceof HTMLOptionElement && name === 'selected') from.selected = next !== null
}

function attributes(from: Element, to: Element): void {
  for (const { name } of [...from.attributes]) {
    if (to.hasAttribute(name)) continue
    from.removeAttribute(name)
    set(from, name, null)
  }
  for (const { name, value } of to.attributes) {
    if (from.getAttribute(name) === value) continue
    from.setAttribute(name, value)
    set(from, name, value)
  }
}

/** Changes the inside of `from` to that of `to`, and keeps each element that both have, so its focus, its scroll and its motion go on. One that both have in the same order is never put in again, which would start its motion over. */
export function patch(from: Element, to: Element): void {
  const keyed = new Map([...from.childNodes].flatMap((node) => (keyOf(node) === null ? [] : [[keyOf(node), node] as const])))
  const nextKeys = new Set([...to.childNodes].map(keyOf))
  const isGoing = (node: Node) => keyOf(node) !== null && !nextKeys.has(keyOf(node))
  const kept = new Set<Node>()
  let at = from.firstChild
  for (const next of [...to.childNodes]) {
    const key = keyOf(next)
    while (at && (isGoing(at) || (key === null && keyOf(at) !== null))) at = at.nextSibling
    const found = key === null ? at : keyed.get(key)
    if (found && found.nodeName === next.nodeName) {
      if (found === at) at = at.nextSibling
      else from.insertBefore(found, at)
      if (found instanceof Element && next instanceof Element) {
        attributes(found, next)
        if (found instanceof HTMLTextAreaElement) {
          if (found.defaultValue !== next.textContent) found.value = found.defaultValue = next.textContent ?? ''
        } else patch(found, next)
      } else if (found.nodeValue !== next.nodeValue) found.nodeValue = next.nodeValue
      keyed.delete(key)
      next.remove()
      kept.add(found)
    } else {
      from.insertBefore(next, at)
      kept.add(next)
    }
  }
  for (const node of [...from.childNodes]) if (!kept.has(node)) node.remove()
}
