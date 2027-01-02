import { escaped } from '../../frame/html/escaped.ts'
import { icon } from '../../frame/html/words.ts'
import { WALLPAPERS, type Wallpaper } from './wallpaper.ts'
import type { Wallpapers } from './wallpapers.ts'

const swatch = ({ id, title, background }: Wallpaper, chosen?: string) =>
  `<button type="button" class="w-swatch" data-key="wall:${id}" data-wall="${id}" aria-pressed="${id === chosen}" aria-label="${title}" title="${title}" style="background:${escaped(background)}"></button>`

/** A place that takes one of the person's own: the control lies over it, unseen. */
const adds = (control: string, title: string, symbol: string) => `<label class="w-swatch w-adds" data-key="adds:${symbol}" title="${title}">${icon(symbol)}${control}</label>`

const group = (title: string, swatches: string[]) => `<h3 class="f-section" data-key="title:${title}">${title}</h3><div class="w-swatches" role="group" aria-label="${title}" data-key="group:${title}">${swatches.join('')}</div>`

/** The list of the wallpapers, and what adds the person's own. */
export function wallpapers({ chosen, color, photo }: Wallpapers): string {
  const of = (all: (Wallpaper | undefined)[]) => all.flatMap((each) => (each ? [swatch(each, chosen?.id)] : []))
  const none = `<button type="button" class="w-swatch w-plain-ground" data-key="wall:none" data-wall="" aria-pressed="${!chosen}" aria-label="None" title="None"></button>`
  return `<aside class="f-surface w-side" data-key="wallpapers" aria-label="Wallpaper"><header class="w-head"><h2 class="f-title">Wallpaper</h2><span class="f-grow"></span><button type="button" class="f-chip-button" data-act="wallpapers">Done</button></header><div class="w-walls">${[
    group('Colors', [none, ...of([...WALLPAPERS.colors, color]), adds(`<input type="color" data-wall-color aria-label="Choose your color" value="${escaped(color?.background ?? '#3b6ea5')}">`, 'Choose your color…', 'eyedropper')]),
    group('Gradients', of(WALLPAPERS.gradients)),
    group('Photos', [...of([...WALLPAPERS.photos, photo]), adds('<input type="file" accept="image/*" data-wall-photo aria-label="Add your photo">', 'Add your photo…', 'plus')]),
  ].join('')}</div><p class="f-secondary w-help">This browser keeps your wallpaper. Your photo is not sent to the server.</p>${photo ? '<footer><button type="button" class="w-button" data-act="remove-photo">Remove Your Photo</button></footer>' : ''}</aside>`
}
