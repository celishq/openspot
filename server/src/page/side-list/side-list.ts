/** A list that stands beside the board: every spot, or the wallpapers. */
export type SideList = 'edit' | 'wallpapers'

/** What a list beside the board shows under its title, and the presses at its foot, if it has any. */
interface SideListParts {
  title: string
  inside: string
  foot?: string
  /** The field that takes the files which a person drops on it. */
  drop?: string
}

/** The list `name` beside the board, with the press that takes it away. */
export const sideList = (name: SideList, { title, inside, foot, drop }: SideListParts) =>
  `<aside class="f-surface w-side w-side-${name}" data-key="side:${name}" aria-label="${title}"${drop ? ` data-drop="${drop}"` : ''}><header class="w-head"><h2 class="f-title">${title}</h2><span class="f-grow"></span><button type="button" class="f-chip-button" data-act="${name}">Done</button></header>${inside}${foot ? `<footer>${foot}</footer>` : ''}</aside>`
