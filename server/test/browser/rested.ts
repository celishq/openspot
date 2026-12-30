import type { Page } from 'playwright'

/** Waits for the next drawing of `page`, then until every motion on it has ended and what it left is gone. */
export const rested = (page: Page) => page.evaluate(async () => {
  const { document, requestAnimationFrame } = globalThis as unknown as { document: { getAnimations: () => { finished: Promise<unknown> }[] }; requestAnimationFrame: (run: () => void) => void }
  const drawn = () => new Promise<void>((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => resolve())))
  await drawn()
  await Promise.allSettled(document.getAnimations().map(({ finished }) => finished))
  await drawn()
})
