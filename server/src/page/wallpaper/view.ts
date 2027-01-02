import { escaped } from '../../frame/html/escaped.ts'
import { icon } from '../../frame/html/words.ts'
import { sideList } from '../side-list/side-list.ts'
import { WALLPAPERS, type Wallpaper } from './wallpaper.ts'
import type { Wallpapers } from './wallpapers.ts'

/** The field of the page that takes a person's own photo. */
export const PHOTO_FIELD = 'openspot.wallpaper'

const wall = ({ id, title, background }: Wallpaper, chosen?: string) =>
  `<button type="button" class="w-wall" data-key="wall:${id}" data-wall="${id}" aria-pressed="${id === chosen}" aria-label="${title}" title="${title}" style="background:${escaped(background)}"></button>`

/** A place that takes one of the person's own: the control lies over it, unseen. */
const adds = (control: string, title: string, symbol: string) => `<label class="w-wall w-adds" data-key="adds:${symbol}" title="${title}">${icon(symbol)}${control}</label>`

const group = (title: string, walls: string[]) => `<h3 class="f-section" data-key="title:${title}">${title}</h3><div class="w-walls" role="group" aria-label="${title}" data-key="group:${title}">${walls.join('')}</div>`

/** The list of the wallpapers, and what adds the person's own. */
export function wallpapers({ chosen, color: { wallpaper: color }, photo: { wallpaper: photo } }: Wallpapers): string {
  const of = (all: (Wallpaper | undefined)[]) => all.flatMap((each) => (each ? [wall(each, chosen?.id)] : []))
  const none = `<button type="button" class="w-wall w-plain-ground" data-key="wall:none" data-wall="" aria-pressed="${!chosen}" aria-label="None" title="None"></button>`
  const groups = [
    group('Colors', [none, ...of([...WALLPAPERS.colors, color]), adds(`<input type="color" data-wall-color aria-label="Choose your color" value="${escaped(color?.background ?? '#3b6ea5')}">`, 'Choose your color…', 'eyedropper')]),
    group('Gradients', of(WALLPAPERS.gradients)),
    group('Photos', [...of([...WALLPAPERS.photos, photo]), adds(`<input type="file" accept="image/*" data-file="${PHOTO_FIELD}" aria-label="Add your photo">`, 'Add your photo…', 'plus')]),
  ]
  return sideList('wallpapers', {
    title: 'Wallpaper',
    inside: `<div class="w-groups">${groups.join('')}</div><p class="f-secondary w-help">This browser keeps your wallpaper. Your photo is not sent to the server.</p>`,
    foot: photo ? '<button type="button" class="w-button" data-act="remove-photo">Remove Your Photo</button>' : undefined,
    drop: PHOTO_FIELD,
  })
}
