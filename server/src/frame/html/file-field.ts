import type { AddedFile } from '../added-file.ts'
import { type Block, id, value } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { fieldLook } from './field.ts'
import { icon } from './words.ts'

const UNITS = ['bytes', 'KB', 'MB', 'GB']

/** The words for so many bytes, such as 1.2 MB. */
export function sizeWords(bytes: number): string {
  const step = Math.min(Math.floor(Math.log10(Math.max(bytes, 1)) / 3), UNITS.length - 1)
  const count = bytes / 1000 ** step
  return `${step && count < 10 ? count.toFixed(1) : Math.round(count)} ${UNITS[step]}`
}

/** How many files the field `block` of a form takes, if any; one that shows the text of a file takes none, and only the Mac app has it. */
export function filesTaken(block: Block): 'one' | 'many' | undefined {
  if (fieldLook(block) === 'multiline') return undefined
  return ({ file: 'one', '[file]': 'many' } as const)[value(block, 'type') ?? '']
}

function row({ id: key, name, size, state }: AddedFile): string {
  const share = state.is === 'coming' ? state.sent * 100 : undefined
  const detail = state.is === 'failed' ? '' : `<span class="f-detail">${share === undefined ? '' : `${Math.floor(share)}% of `}${sizeWords(size)}</span>`
  const failed = state.is === 'failed' ? `<span class="w-failed" role="alert"><span class="w-error">${escaped(state.why)}</span> <button type="button" class="w-link" data-resend="${key}">Try again</button></span>` : ''
  const bar = share === undefined ? '' : `<span class="f-bar w-sending"><i style="left:0;width:${share}%;background:var(--f-accent)"></i></span>`
  return `<div class="w-added" data-key="added:${key}"><span class="f-title f-truncate">${escaped(name)}</span>${detail}<button type="button" class="w-remove" data-remove="${key}" aria-label="${escaped(`Remove ${name}`)}" title="Remove">${icon('xmark')}</button>${failed}${bar}</div>`
}

/** The field `block` that takes files from a press or a drop: with a row for each of `added`. */
export function fileField(block: Block, label: string, added: AddedFile[]): string {
  const name = escaped(id(block))
  const isMany = filesTaken(block) === 'many'
  const words = isMany ? (added.length ? 'Add more files…' : 'Choose files…') : added.length ? 'Choose another file…' : 'Choose a file…'
  return `<div class="w-field w-files" data-key="${name}" data-drop="${name}"><span class="w-label">${escaped(label)}</span>${added.map(row).join('')}<label class="w-choose" data-key="choose:${name}">${icon('paperclip', 'f-secondary')}<span>${words}</span><input type="file" data-file="${name}" aria-label="${escaped(label)}"${isMany ? ' multiple' : ''}></label></div>`
}
