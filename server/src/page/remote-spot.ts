import { type Block, id, labelOf, value } from '../frame/blocks.ts'
import { SIZES, type Size } from '../frame/html/card.ts'

/** A spot that the person may run, as the list of the server says it. */
export interface RemoteSpot {
  id: string
  title: string
  detail: string
  icon: string
  /** The sizes that its card may have, its own first. */
  sizes: Size[]
  /** Whether a search asks it. */
  isSearched: boolean
  /** The words beside its title that find it. */
  keywords?: string[]
}

export const isSize = (text: unknown): text is Size => typeof text === 'string' && Object.hasOwn(SIZES, text)

/** The spot that a `block` of the list says. */
export function spotOf(block: Block): RemoteSpot {
  const sizes = (value(block, 'data.sizes') ?? '').split(',').filter(isSize)
  return { id: id(block), title: labelOf(block), detail: value(block, 'detail') ?? '', icon: value(block, 'icon') ?? 'circle', sizes: sizes.length ? sizes : ['wide', 'small', 'square', 'strip', 'large'], isSearched: value(block, 'data.searched') === 'true' }
}
