import { type Block, value, values } from './blocks.ts'
import { Sort } from './sort.ts'

/** A column of a list: the `data.` key of its cells, its title, and whether it holds numbers. */
export interface Column {
  key: string
  title: string
  isNumber: boolean
}

const PREFIX = 'column.'

/** The text of `item` in the column `key`. */
export const cell = (item: Block, { key }: Pick<Column, 'key'>) => value(item, `data.${key}`) ?? ''

/** The columns that a list box names, in its order, and how its spot says that it's sorted. */
export class Columns {
  readonly all: Column[]
  /** Nothing when a person can't sort it. */
  readonly sort?: Sort

  constructor(list: Block) {
    const numbers = values(list, 'numbers')
    this.all = list.fields.filter(({ key, value: title }) => key.length > PREFIX.length && key.startsWith(PREFIX) && title).map(({ key, value: title }) => {
      const name = key.slice(PREFIX.length)
      return { key: name, title, isNumber: numbers.includes(name) }
    })
    const sort = list.fields.find(({ key }) => key === 'sort')
    this.sort = sort && new Sort(sort.value)
  }

  /** The column that a narrow row shows at its end. */
  get amount(): Column | undefined {
    return this.all.find(({ isNumber }) => isNumber)
  }

  /** How a list is sorted once a person asks for the column `key`: from its largest number or its first word, or the other way when they last `asked` for it. */
  sorted(key: string, asked = this.sort): Sort {
    const isNumber = this.all.some((column) => column.key === key && column.isNumber)
    return Sort.by(key, asked?.key === key ? !asked.isDown : isNumber)
  }
}
