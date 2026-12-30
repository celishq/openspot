import { type Block, labelOf } from '../blocks.ts'
import { cell, type Column } from '../columns.ts'
import type { Sort } from '../sort.ts'
import { escaped } from './escaped.ts'

/** The columns of a list that fit in its sheet, how wide each is, as CSS, and how the list is sorted when a person can sort it. */
export interface Table {
  columns: Column[]
  template: string
  sort?: Sort
  /** The column that the spot is asked to sort by. */
  asked?: string
}

/** The columns that a person reads first; the others are quieter. */
const FIRST = 3

const classOf = ({ isNumber }: Column, more = '') => ` class="${['w-cell', isNumber ? 'w-number' : '', more].filter(Boolean).join(' ')}"`

/** The titles of the columns, each a press that sorts by it when a person can. */
export function titles({ columns, sort, asked }: Table): string {
  const drawn = columns.map((column) => {
    const { key, title } = column
    if (!sort) return `<span${classOf(column)}>${escaped(title)}</span>`
    const isSorted = sort.key === key
    const says = isSorted ? `, ${sort.isDown ? 'descending' : 'ascending'}` : ''
    return `<button type="button"${classOf(column, [isSorted ? 'w-sorted' : '', asked === key ? 'w-asked' : ''].filter(Boolean).join(' '))} data-sort="${escaped(key)}" aria-label="${escaped(`Sort by ${title}${says}`)}">${escaped(title)}${isSorted ? ` ${sort.isDown ? '↓' : '↑'}` : ''}</button>`
  })
  return `<div class="w-titles" data-key="titles">${drawn.join('')}</div>`
}

/** What a row shows in each column, or its title alone when it has nothing for any, such as one that adds a row. */
export function cells(item: Block, { columns }: Table): string {
  const texts = columns.map((column) => cell(item, column))
  if (!texts.some(Boolean)) return `<span class="w-cell w-whole">${escaped(labelOf(item))}</span>`
  return columns.map((column, index) => `<span${classOf(column, index < FIRST ? '' : 'w-quiet')}>${escaped(texts[index])}</span>`).join('')
}
