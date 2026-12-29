/** One step toward a state: a press, words typed, or a wait until the page shows what is `at` the selector. */
export type Step = { does: 'click' | 'type' | 'see'; at: string; words?: string }

/** A state of the page: how the stage names it, and the presses that lead there from the sign-in. */
export interface PageState {
  title: string
  steps: Step[]
}

const click = (at: string): Step => ({ does: 'click', at })
const see = (at: string): Step => ({ does: 'see', at })
const type = (at: string, words: string): Step => ({ does: 'type', at, words })

const IN = click('[data-act="sign-in"]')
const open = (id: string) => [IN, click(`[data-open="${id}"]`)]

/** Every state that the demo shows, by name. */
export const STATES: Record<string, PageState> = {
  'sign-in': { title: 'Sign in', steps: [] },
  join: { title: 'Join', steps: [click('[data-act="new"]')] },
  waiting: { title: 'Joined, not added yet', steps: [click('[data-act="new"]'), type('[data-name]', 'Maria Silva'), click('[type="submit"]'), see('.w-code')] },
  home: { title: 'Home', steps: [IN, see('.w-list')] },
  list: { title: 'A list', steps: [...open('refunds'), see('[data-press="new"]')] },
  long: { title: 'A long list', steps: [...open('orders'), see('[data-press="10482"]')] },
  detail: { title: 'A page of an item', steps: [...open('orders'), click('[data-press="10482"]'), see('[data-press="track"]')] },
  form: { title: 'A form', steps: [...open('refunds'), click('[data-press="new"]'), see('[data-field="order"]')] },
  refused: { title: 'A refused form', steps: [...open('refunds'), click('[data-press="new"]'), type('[data-field="order"]', '10482'), type('[data-field="amount"]', '150'), click('[type="submit"]'), see('.w-form .w-error')] },
  approval: { title: 'An approval', steps: [...open('refunds'), click('[data-press="jobs"]'), see('[data-press="approve"]')] },
  undo: { title: 'An action to undo', steps: [...open('deploys'), click('[data-more="web"]'), click('.w-menu [data-entry="0"]'), see('.w-toast')] },
  menu: { title: 'The menu', steps: [...open('deploys'), click('[data-more="web"]'), see('.w-menu')] },
  empty: { title: 'Nothing here', steps: [...open('invoices'), see('.w-sheet .w-empty')] },
  loading: { title: 'Loading', steps: open('orders') },
  failed: { title: 'A spot that fails', steps: [...open('status'), see('.w-sheet .w-error')] },
}

/** The start of the name of a state that shows one of the app's own sample frames. */
export const FRAME = 'frame:'
export const FRAME_STEPS = [...open('sample'), see('.w-sheet .f-root, .w-sheet .w-form')]

/** The looks to choose from, by name. Each is a still picture in HTML; nothing in it can be pressed. */
export const LOOKS: Record<string, { title: string; says: string }> = {
  a: { title: 'A · Panel', says: 'The app itself: one narrow panel in the middle, and a spot opens in its place.' },
  b: { title: 'B · Panel and sheet', says: "The panel stays on the left, and a spot opens beside it, in a sheet a half wider than the app's." },
  c: { title: 'C · Board', says: 'The cards fill the window, and a spot opens over them.' },
}

/** The states that each look is drawn in. */
export const DRAWN = ['home', 'list', 'form', 'approval']
