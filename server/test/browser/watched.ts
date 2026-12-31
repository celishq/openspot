import type { Page } from 'playwright'

/** Every text that the page showed at `at` since it was watched, each once in a row. */
export const watch = (page: Page, at: string) => page.evaluate((selector) => {
  const { document, MutationObserver } = globalThis as unknown as { document: { querySelector: (at: string) => { textContent: string } | null; body: object }; MutationObserver: new (hear: () => void) => { observe: (at: object, of: object) => void } }
  const seen: string[] = []
  const look = () => {
    const now = document.querySelector(selector)?.textContent.replace(/\s+/g, ' ').trim() ?? ''
    if (seen.at(-1) !== now) seen.push(now)
  }
  look()
  new MutationObserver(look).observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true })
  Object.assign(globalThis, { seen })
}, at)

/** What `watch` saw by now. */
export const seen = (page: Page) => page.evaluate(() => (globalThis as unknown as { seen: string[] }).seen)
