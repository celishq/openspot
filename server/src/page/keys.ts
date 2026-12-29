/** The keys of the page, each with what it does; `mod` stands for ⌘ or Ctrl. */
const KEYS: [keys: string, does: string][] = [
  ['Any letter or /', 'Search'],
  ['← ↑ → ↓', 'Step between cards and rows'],
  ['↩', 'Open'],
  ['mod K', 'Actions of the card or the row'],
  ['mod ↩', 'Press the main button'],
  ['1 to 9', 'Press that button of a spot'],
  ['Esc', 'Go back one step'],
  ['Hold mod', 'Arrange the board'],
  ['?', 'Show these keys'],
]

/** The sheet that lists the keys. */
export const keys = () =>
  `<div class="w-over" data-key="keys"><div class="w-shade" data-act="keys"></div><section class="f-surface w-keys" role="dialog" aria-label="Keys"><h2 class="f-title">Keys</h2><dl>${KEYS.map(([key, does]) => `<dt>${key.replace('mod', '<span class="w-mod">⌘</span>')}</dt><dd>${does}</dd>`).join('')}</dl></section></div>`
