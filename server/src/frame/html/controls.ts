import { type Block, id, value, values } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { fieldLook } from './field.ts'
import { colourOf } from './number.ts'
import { icon, MAC_WORDS } from './words.ts'

/** One choice of a field: what the field takes when it's chosen, its words and its colour. */
export interface Option {
  value: string
  title: string
  icon?: string
  colour?: string
}

/** The options of the field `block`. */
export const optionsOf = (block: Block): Option[] =>
  block.children.map((child) => ({ value: value(child, 'value') ?? id(child), title: value(child, 'title') ?? id(child), icon: value(child, 'icon'), colour: value(child, 'color') }))

/** The type of input that a browser shows for a type of field. */
const INPUTS: Record<string, string> = { secret: 'password', url: 'url', date: 'date' }

/** The keyboard that a phone shows for a type of field. */
const KEYBOARDS: Record<string, string> = { number: 'decimal', duration: 'decimal', url: 'url' }

/** The types of field that only the Mac app can fill in; a form of the page takes files all the same. */
const MAC_ONLY = new Set(['file', '[file]', 'shortcut', 'hotkey', 'attachment'])

const flag = (name: string, on: boolean) => (on ? ` ${name}` : '')

/** Whether the field `block` is on, as a switch or a tick. */
const isOn = (given: string[]) => given.at(-1) === 'true'

function choice(block: Block, given: string[], named: string): string {
  const options = optionsOf(block)
  const look = fieldLook(block)
  const isMany = value(block, 'type')?.startsWith('[') === true
  if (isMany || look === 'list' || look === 'swatches') {
    const swatches = look === 'swatches'
    const each = options.map((option) => {
      const input = `<input type="${isMany ? 'checkbox' : 'radio'}"${named} value="${escaped(option.value)}"${flag('checked', given.includes(option.value))} aria-label="${escaped(option.title)}">`
      return swatches ? `<label class="w-swatch" style="--w-colour:${colourOf(option.colour) ?? 'var(--f-ink)'}">${input}<i></i></label>`
        : `<label class="f-row w-option">${input}${icon(option.icon, 'f-row-icon')}<span class="f-title f-truncate">${escaped(option.title)}</span></label>`
    })
    return `<div class="${swatches ? 'f-swatches' : 'f-rows w-options'}" role="${isMany ? 'group' : 'radiogroup'}">${each.join('')}</div>`
  }
  const chosen = given.at(-1)
  const none = options.some((option) => option.value === chosen) ? '' : `<option value="" selected>${escaped(value(block, 'placeholder') ?? 'Choose…')}</option>`
  return `<select class="w-select"${named}>${none}${options.map((option) => `<option value="${escaped(option.value)}"${flag('selected', option.value === chosen)}>${escaped(option.title)}</option>`).join('')}</select>`
}

/** The control that changes the field `block`, which holds `given`: a switch, a menu, a slider or a box of text. */
export function control(block: Block, given = values(block, 'value')): string {
  const look = fieldLook(block) ?? 'text'
  const type = value(block, 'type') ?? 'text'
  const isFixed = value(block, 'readonly') === 'true'
  const label = value(block, 'title') ?? id(block)
  const named = ` data-field="${escaped(id(block))}" data-type="${escaped(type)}" name="${escaped(id(block))}" aria-label="${escaped(label)}"${flag('disabled', isFixed && look !== 'multiline')}${flag('required', value(block, 'required') === 'true' && type !== 'bool')}`
  if (MAC_ONLY.has(type)) return `<span class="f-detail">${MAC_WORDS}</span>`
  if (look === 'bool' || look === 'tick' || type === 'bool') return `<input type="checkbox"${look === 'tick' ? '' : ' role="switch"'} class="${look === 'tick' ? 'w-tick' : 'w-switch'}"${named}${flag('checked', isOn(given))}>`
  if (type === 'choice' || type === '[choice]' || block.children.length) return choice(block, given, named)
  if (look === 'slider') {
    const low = value(block, 'min') ?? '0'
    return `<input type="range" class="w-slider"${named} min="${escaped(low)}" max="${escaped(value(block, 'max') ?? '100')}" value="${escaped(given.at(-1) ?? low)}">`
  }
  const text = given.at(-1) ?? ''
  const placeholder = escaped(value(block, 'placeholder') ?? '')
  if (look === 'multiline') return `<textarea class="f-field w-text"${named}${flag('readonly', isFixed)} placeholder="${placeholder}">${escaped(text)}</textarea>`
  const kind = type === 'date' && text.includes('T') ? 'text' : INPUTS[type] ?? 'text'
  return `<input type="${kind}" class="f-field w-text"${named}${KEYBOARDS[type] ? ` inputmode="${KEYBOARDS[type]}"` : ''} placeholder="${placeholder}" value="${escaped(text)}" autocomplete="off">`
}

/** Whether the field `block` of a form takes files, less one that shows the text of a file, which only the Mac app has. */
export const takesFiles = (block: Block): boolean => ['file', '[file]'].includes(value(block, 'type') ?? '') && fieldLook(block) !== 'multiline'

/** Whether the control of `block` fills its room, so its title stands over it and not beside it. */
export function fills(block: Block): boolean {
  const look = fieldLook(block) ?? 'text'
  return !['bool', 'tick', 'slider'].includes(look) && value(block, 'type') !== 'bool' && !(value(block, 'type') === 'choice' && look === 'choice')
}

/** A field that a person can change, with its title over it or beside it. */
export function liveField(block: Block): string {
  const title = value(block, 'title')
  const words = title ? `<span class="${fills(block) ? 'w-label' : 'f-title f-truncate'}">${escaped(title)}</span>` : ''
  if (fills(block)) return `<label class="w-field">${words}${control(block)}</label>`
  return `<label class="f-line">${icon(value(block, 'icon'), 'f-icon f-secondary f-symbol')}${words}<span class="f-grow"></span>${control(block)}</label>`
}
