/** One step toward a state: a press, a right click, words typed, a key, or a wait until the page shows what is `at` the selector. */
export type Step = { does: 'click' | 'actions' | 'type' | 'key' | 'see'; at: string; words?: string }

/** A state of the page: how the stage names it, and the presses that lead there from the sign-in. */
export interface PageState {
  title: string
  steps: Step[]
}

const click = (at: string): Step => ({ does: 'click', at })
const actions = (at: string): Step => ({ does: 'actions', at })
const see = (at: string): Step => ({ does: 'see', at })
const type = (at: string, words: string): Step => ({ does: 'type', at, words })

const IN = click('[data-act="sign-in"]')
const open = (id: string) => [IN, click(`[data-open="${id}"]`)]

/** Every state that the demo shows, by name. */
export const STATES: Record<string, PageState> = {
  'sign-in': { title: 'Sign in', steps: [] },
  join: { title: 'Join', steps: [click('[data-act="new"]')] },
  waiting: { title: 'Joined, not added yet', steps: [click('[data-act="new"]'), type('[data-name]', 'Maria Silva'), click('[type="submit"]'), see('.w-code')] },
  'no-role': { title: 'A member with no role', steps: [IN, see('[data-act="again"]')] },
  person: { title: 'Who you are', steps: [...open('openspot.account'), see('[data-press="copy"]')] },
  stranger: { title: 'Signed in, not a member', steps: [...open('openspot.account'), see('[data-press="copy"]')] },
  board: { title: 'The board', steps: [IN, see('.w-board')] },
  edit: { title: 'Edit the board', steps: [IN, click('[data-open="openspot.edit-board"]'), click('.w-edit [data-hide="flags"]'), see('.w-edit [data-show]')] },
  search: { title: 'A search', steps: [IN, see('.w-board'), type('[data-find]', 'maria'), see('[data-found="refunds"]')] },
  'search-spot': { title: 'A search that finds a spot', steps: [IN, see('.w-board'), type('[data-find]', 'or'), see('.w-tall')] },
  unfound: { title: 'A search that finds nothing', steps: [IN, see('.w-board'), type('[data-find]', 'nobody@example.com'), see('.w-results .w-empty')] },
  keys: { title: 'The keys', steps: [IN, see('.w-board'), { does: 'key', at: 'body', words: '?' }, see('.w-keys')] },
  list: { title: 'A list', steps: [...open('refunds'), see('[data-press="new"]')] },
  long: { title: 'A long list', steps: [...open('orders'), see('[data-press="10482"]')] },
  detail: { title: 'A page of an item', steps: [...open('orders'), click('[data-press="10482"]'), see('[data-press="track"]')] },
  form: { title: 'A form', steps: [...open('refunds'), click('[data-press="new"]'), see('[data-field="order"]')] },
  refused: { title: 'A refused form', steps: [...open('refunds'), click('[data-press="new"]'), type('[data-field="order"]', '10482'), type('[data-field="amount"]', '150'), click('[type="submit"]'), see('.w-form .w-error')] },
  approval: { title: 'An approval', steps: [...open('refunds'), click('[data-press="jobs"]'), see('[data-press="approve"]')] },
  undo: { title: 'An action to undo', steps: [...open('deploys'), actions('[data-press="web"]'), click('.w-menu [data-entry="0"]'), see('.w-toast')] },
  menu: { title: 'The menu', steps: [...open('deploys'), actions('[data-press="web"]'), see('.w-menu')] },
  empty: { title: 'Nothing here', steps: [...open('invoices'), see('.w-sheet .w-empty')] },
  loading: { title: 'Loading', steps: open('orders') },
  failed: { title: 'A spot that fails', steps: [...open('status'), see('.w-sheet .w-error')] },
}

/** The start of the name of a state that shows one of the app's own sample frames. */
export const FRAME = 'frame:'
export const FRAME_STEPS = [...open('sample'), see('.w-sheet .f-root, .w-sheet .w-form')]
