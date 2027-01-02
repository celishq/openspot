import { type Block, values } from './blocks.ts'

const SAID = ['item', 'title', 'detail', 'keywords']

/** Whether each word of `query` is in what the row `block` says or is known by. */
export function finds(block: Block, query: string): boolean {
  const text = SAID.flatMap((key) => values(block, key)).join(' ').toLowerCase()
  return query.trim().toLowerCase().split(/\s+/).every((word) => text.includes(word))
}
