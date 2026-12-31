import { type Block, id, value } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { icon } from './words.ts'

/** A file that a person added to a form, as its row shows it: how much of it was sent, from 0 to 1, the text that the action takes once all of it was, or why it wasn't. */
export interface AddedFile {
  id: number
  name: string
  size: number
  sent: number
  text?: string
  error?: string
}

const UNITS = ['bytes', 'KB', 'MB', 'GB']

/** The words for so many bytes, such as 1.2 MB. */
export function sizeWords(bytes: number): string {
  const step = Math.min(Math.floor(Math.log10(Math.max(bytes, 1)) / 3), UNITS.length - 1)
  const count = bytes / 1000 ** step
  return `${step && count < 10 ? count.toFixed(1) : Math.round(count)} ${UNITS[step]}`
}

function row({ id: key, name, size, sent, text, error }: AddedFile): string {
  const isComing = text === undefined && error === undefined
  const detail = error === undefined ? `<span class="f-detail">${isComing ? `${Math.floor(sent * 100)}% of ` : ''}${sizeWords(size)}</span>` : ''
  const failed = error === undefined ? '' : `<span class="w-failed" role="alert"><span class="w-error">${escaped(error)}</span> <button type="button" class="w-link" data-resend="${key}">Try again</button></span>`
  const bar = isComing ? `<span class="f-bar w-sending"><i style="left:0;width:${sent * 100}%;background:var(--f-accent)"></i></span>` : ''
  return `<div class="w-added" data-key="added:${key}"><span class="f-title f-truncate">${escaped(name)}</span>${detail}<button type="button" class="w-remove" data-remove="${key}" aria-label="${escaped(`Remove ${name}`)}" title="Remove">${icon('xmark')}</button>${failed}${bar}</div>`
}

/** The field `block` that takes files from a press or a drop: with a row for each of `added`. */
export function fileField(block: Block, label: string, added: AddedFile[]): string {
  const name = escaped(id(block))
  const isMany = value(block, 'type') === '[file]'
  const words = isMany ? (added.length ? 'Add more files…' : 'Choose files…') : added.length ? 'Choose another file…' : 'Choose a file…'
  return `<div class="w-field w-files" data-key="${name}" data-drop="${name}"><span class="w-label">${escaped(label)}</span>${added.map(row).join('')}<label class="w-choose" data-key="choose:${name}">${icon('paperclip', 'f-secondary')}<span>${words}</span><input type="file" data-file="${name}" aria-label="${escaped(label)}"${isMany ? ' multiple' : ''}></label></div>`
}
