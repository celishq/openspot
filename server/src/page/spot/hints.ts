import { escaped } from '../../frame/html/escaped.ts'

/** What the keys do on the shown sheet: what Return does to a row, whether there is a menu of actions, and how many rows are selected where they can be. */
export interface Hints {
  opens?: string
  hasMenu: boolean
  selected?: number
}

const MOD = '<span class="w-mod">⌘</span>'

const words = (keys: string, does: string) => `<kbd>${keys}</kbd>${escaped(does)}`
const press = (act: string, keys: string, does: string, isOn = false) => `<button type="button" class="w-hint${isOn ? ' w-on' : ''}" data-act="${act}">${words(keys, does)}</button>`
const key = (keys: string, does: string) => `<span class="w-hint">${words(keys, does)}</span>`

/** The keys of the shown sheet, on a line below it, as in the app; a phone, which has none, says only what is selected and what to do with it. */
export function hints({ opens, hasMenu, selected }: Hints, { isPhone, isMenuOpen }: { isPhone: boolean; isMenuOpen: boolean }): string {
  if (isPhone && selected === undefined) return ''
  const keys = selected ? [`<b class="w-hint" role="status">${selected} selected</b>`, press('unselect', 'Esc', 'Clear')]
    : isPhone ? [] : selected === undefined ? (opens ? [key('↩', opens)] : []) : [key('↩', 'Select'), key('⇧↓', 'Select more'), press('select-all', `${MOD}A`, 'Select all')]
  const all = [...keys, ...(hasMenu ? [press('menu', `${MOD}K`, selected && selected > 1 ? `Actions for ${selected}` : 'Actions', isMenuOpen)] : [])]
  return all.length ? `<footer class="f-surface w-hints" data-key="hints">${all.join('')}</footer>` : ''
}
