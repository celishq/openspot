/** The keys of the page, each with what it does; `mod` stands for ⌘ or Ctrl. */
const KEYS: [keys: string, does: string][] = [
  ['Any letter or /', 'Search'],
  ['← ↑ → ↓', 'Step between cards, rows and buttons'],
  ['↩', 'Open'],
  ['mod K or right-click', 'Actions of the card or the row'],
  ['mod ↩', 'Press the main button'],
  ['mod Z', 'Undo, while it can be'],
  ['1 to 9', 'Select that button of a spot'],
  ['mod [ or mod ]', 'Go back or forward a page'],
  ['Esc', 'Go back one step'],
  ['Hold mod', 'Arrange the board'],
  ['?', 'Show these keys'],
]

/** The sheet that lists the keys. */
export const keys = () =>
  `<div class="w-over" data-key="keys"><div class="w-shade" data-act="close-over"></div><section class="f-surface w-keys" role="dialog" aria-label="Keys"><h2 class="f-title">Keys</h2><dl>${KEYS.map(([key, does]) => `<dt>${key.replaceAll('mod', '<span class="w-mod">⌘</span>')}</dt><dd>${does}</dd>`).join('')}</dl></section></div>`
