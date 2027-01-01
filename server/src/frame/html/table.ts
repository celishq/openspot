import { type Block, labelOf } from '../blocks.ts'
import { type Column, lines } from '../columns.ts'
import type { Sort } from '../sort.ts'
import { escaped } from './escaped.ts'

/** The columns of a list, how wide each is, as CSS, and how the list is sorted when a person can sort it. */
export interface Table {
  columns: Column[]
  template: string
  /** How wide the sheet around it is, in points. */
  width: number
  /** Whether its columns stand close, with titles of two lines. */
  isTight: boolean
  /** Whether it's wider than its sheet, so it scrolls sideways under its first column. */
  scrolls: boolean
  /** How wide it is itself where it may scroll, in points. */
  across?: number
  /** Whether its last column stays in sight as it scrolls. */
  isPinned: boolean
  sort?: Sort
  /** The column that the spot is asked to sort by. */
  asked?: string
}

/** The columns that a person reads first; the others are quieter. */
const FIRST = 3

const classOf = ({ isNumber }: Column, more = '') => ` class="${['w-cell', isNumber ? 'w-number' : '', more].filter(Boolean).join(' ')}"`

/** The titles of the columns, each a press that sorts by it when a person can. */
export function titles({ columns, sort, asked, isTight }: Table): string {
  const drawn = columns.map((column) => {
    const { key, title } = column
    if (!sort) return `<span${classOf(column)}>${escaped(title)}</span>`
    const isSorted = sort.key === key
    const arrow = isSorted ? ` ${sort.isDown ? '↓' : '↑'}` : ''
    const says = isSorted ? `, ${sort.isDown ? 'descending' : 'ascending'}` : ''
    return `<button type="button"${classOf(column, [isSorted ? 'w-sorted' : '', asked === key ? 'w-asked' : ''].filter(Boolean).join(' '))} data-sort="${escaped(key)}" aria-label="${escaped(`Sort by ${title}${says}`)}">${escaped(title)}${arrow && isTight ? `<i class="w-arrow">${arrow}</i>` : arrow}</button>`
  })
  return `<div class="w-titles" data-key="titles">${drawn.join('')}</div>`
}

/** Whether a number is nothing, such as $0.00, so the others stand out. */
const isZero = (text: string) => /\d/.test(text) && !/[1-9]/.test(text)

const toneOf = ({ isNumber }: Column, index: number, texts: string[]) => (isNumber && texts.length === 1 && isZero(texts[0]) ? 'w-zero' : index < FIRST ? '' : 'w-quiet')

/** What a row shows in each column, or its title alone when it has nothing for any, such as one that adds a row. */
export function cells(item: Block, { columns }: Table): string {
  const texts = columns.map((column) => lines(item, column))
  if (!texts.some((each) => each.some(Boolean))) return `<span class="w-cell w-whole">${escaped(labelOf(item))}</span>`
  return columns.map((column, index) => `<span${classOf(column, toneOf(column, index, texts[index]))}>${texts[index].length > 1 ? texts[index].map((text) => `<span class="w-of${column.isNumber && isZero(text) ? ' w-zero' : ''}">${escaped(text)}</span>`).join('') : escaped(texts[index][0] ?? '')}</span>`).join('')
}
