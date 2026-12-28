import { type Block, blocks, grouped, id, patched, value, values, word } from './blocks.ts'
import { readFrame } from './tree.ts'

/** The buttons of a frame that show in a menu: those that act on an item, and those that act on the spot. */
export interface Menu {
  ofItem: (item: Block) => Block[]
  ofSpot: Block[]
}

/** The menus of the frame `text`, with the buttons inside a button in its place. A button that stands in a layout is in none, since it shows there. */
export function menuOf(text: string): Menu {
  const read = patched(grouped(blocks(text)))
  const { written, rows } = readFrame(text)
  const kinds = new Map(read.map((block) => [id(block), word(block)]))
  const parentOf = (block: Block) => value(block, 'parent')
  const isIn = (block: Block, ...of: string[]) => of.includes(kinds.get(parentOf(block) ?? '') ?? '')
  const buttons = read.filter((block) => word(block) === 'button' && id(block) !== 'press' && !isIn(block, 'button'))
  const acts = buttons.filter((block) => value(block, 'scope') !== undefined || isIn(block, 'items', 'item', 'peek') || !written)
  const onSpot = acts.filter((block) => value(block, 'scope') === 'spot' || (value(block, 'scope') === undefined && !isIn(block, 'items', 'item', 'peek') && !rows.some((row) => word(row.block) === 'item')))
  const onItem = acts.filter((block) => !onSpot.includes(block))
  const opened = (block: Block): Block[] => {
    const inside = read.filter((each) => word(each) === 'button' && parentOf(each) === id(block))
    return inside.length ? inside : [block]
  }
  return {
    ofSpot: onSpot.flatMap(opened),
    ofItem: (item) => onItem.filter((block) => !values(item, 'hides').includes(id(block)) && (!isIn(block, 'item') || parentOf(block) === id(item))).flatMap(opened),
  }
}
