import { type Block, value, values } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { colourOf } from './number.ts'
import { icon, line, titled } from './words.ts'

/** The look a field asks for: its variant, else its type, such as slider, tick, bool, choice or shortcut. */
export const fieldLook = (block: Block) => value(block, 'variant') ?? value(block, 'type')

/** A switch drawn on or off. */
const toggle = (on: boolean, mini: boolean) => `<span class="f-switch${on ? ' f-on' : ''}${mini ? ' f-mini' : ''}"></span>`

/** A switch: words and a mini switch, or a tick. */
function switchPart(block: Block, colour?: string): string {
  const on = value(block, 'value') === 'true'
  if (fieldLook(block) === 'tick') {
    const ink = colour ? ` style="color:${colour}"` : ''
    const mark = on ? `<span class="f-tick-check"${ink}>${icon('checkmark')}</span>` : `<i class="f-tick-ring"${ink}></i>`
    return `<span class="f-tick-line${on ? ' f-on' : ''}"><span class="f-tick-mark">${mark}</span>${titled(block)}</span>`
  }
  const iconName = value(block, 'icon')
  const hasWords = value(block, 'title') !== undefined || value(block, 'detail') !== undefined
  return `<span class="f-card-switch">${hasWords ? `${iconName ? icon(iconName, 'f-glyph') : ''}${titled(block)}<span class="f-grow"></span>` : ''}${toggle(on, true)}</span>`
}

/** A choice: its chosen option with a chevron, or swatches. */
function choice(block: Block): string {
  const chosen = value(block, 'value')
  const options = block.children.filter((child) => child.fields[0].key === 'option').map((child) => ({ id: value(child, 'value') ?? child.fields[0].value, title: value(child, 'title') ?? child.fields[0].value, colour: value(child, 'color') }))
  if (fieldLook(block) === 'swatches') {
    const colours = options.some((option) => option.colour) ? options.map((option) => option.colour ?? '') : values(block, 'color')
    return `<span class="f-swatches">${colours.map((colour) => `<i class="${colour === chosen ? 'f-on' : ''}" style="background:${colourOf(colour) ?? 'var(--f-ink)'}"></i>`).join('')}</span>`
  }
  const picked = options.find((option) => option.id === chosen) ?? options[0]
  const menu = `<span class="f-menu">${escaped(picked?.title ?? value(block, 'title') ?? '')}<span class="f-chevron">⌃⌄</span></span>`
  return `<span class="f-center">${menu}</span>`
}

/** A field: a slider, a key, a switch, a menu, or a box of text with its value or its placeholder. */
export function stillField(block: Block, colour?: string): string {
  const type = fieldLook(block)
  if (type === 'bool' || type === 'tick') return switchPart(block, colour)
  if (type === 'choice' || type === 'swatches') return choice(block)
  if (type === 'slider') {
    const low = Number(value(block, 'min') ?? 0)
    const high = Number(value(block, 'max') ?? 100)
    const level = Number(value(block, 'value') ?? low)
    const share = high > low ? Math.min(Math.max((level - low) / (high - low), 0), 1) : 0
    return line(block, `<span class="f-slider"><i style="width:${share * 100}%"></i><b style="left:${share * 100}%"></b></span>`)
  }
  if (type === 'hotkey' || type === 'shortcut') return line(block, `<span class="f-key">${escaped(value(block, 'value') ?? '')}</span>`)
  const text = value(block, 'value')
  const multiline = type === 'multiline'
  return `<span class="f-field${multiline ? ' f-multiline' : ''}">${text ? escaped(text) : `<span class="f-secondary">${escaped(value(block, 'placeholder') ?? value(block, 'title') ?? '')}</span>`}</span>`
}
