import { type Block, value } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { iconSVG } from './icons.ts'
import { colourOf } from './number.ts'

/** The words that say a part works only in the Mac app. */
export const MAC_WORDS = 'Needs the Mac app'

/** The colour a tone such as good or bad gives its words. */
export const toneColour = (tone?: string) => (tone === 'good' || tone === 'warn' || tone === 'bad' ? colourOf(tone) : undefined)

export const icon = (name?: string, classes = 'f-icon') => (name ? `<span class="${classes}">${iconSVG(name)}</span>` : '')

/** A picture: a file the site serves with the store, or an icon. */
export const picture = (name?: string, isLive = false) => (name?.startsWith('/store/') || (isLive && name?.startsWith('https://')) ? `<img src="${escaped(name)}" alt="" loading="lazy">` : icon(name))

/** A title over a detail, as the app's words of a part draw them. */
export function titled(block: Block, colour?: string, size?: string): string {
  const title = value(block, 'title') ?? (block.fields[0].key === 'text' ? value(block, 'value') : undefined)
  const detail = value(block, 'detail')
  const tone = toneColour(value(block, 'tone'))
  const titleColour = detail === undefined ? tone ?? colour : colour
  const css = [titleColour && `color:${titleColour}`, size && `font-size:${size}`].filter(Boolean).join(';')
  const head = title === undefined ? '' : `<span class="f-title"${css ? ` style="${css}"` : ''}>${escaped(title)}</span>`
  const foot = detail === undefined ? '' : `<span class="f-detail"${tone ?? colour ? ` style="color:${tone ?? `color-mix(in srgb, ${colour} 70%, transparent)`}"` : ''}>${escaped(detail)}</span>`
  return `<span class="f-words">${head}${foot}</span>`
}

/** What names a spot or an item: its picture, then its title over its detail, each cut where its room ends. The title is a `tag`. */
export const header = ({ picture, title, detail, tag = 'span' }: { picture: string; title: string; detail?: string; tag?: 'span' | 'h1' }) =>
  `${picture}<span class="f-words"><${tag} class="f-title f-truncate">${escaped(title)}</${tag}>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}</span>`

/** A line of a part: an icon, a title, a detail at the far side, and a control at the end. */
export function line(block: Block, end = ''): string {
  const iconName = value(block, 'icon')
  const title = value(block, 'title')
  const detail = value(block, 'detail')
  return `<span class="f-line">${iconName ? icon(iconName, 'f-icon f-secondary f-symbol') : ''}${title ? `<span class="f-title f-truncate">${escaped(title)}</span>` : ''}<span class="f-grow"></span>${detail ? `<span class="f-detail f-truncate">${escaped(detail)}</span>` : ''}${end}</span>`
}
