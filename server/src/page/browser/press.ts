import { type Block, id, labelOf, value } from '../../frame/blocks.ts'
import { menuOf } from '../../frame/menu.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import { titled } from '../actions.ts'
import type { Inputs } from '../remote-spots.ts'
import type { Entry } from '../view.ts'

/** What a press runs: the block pressed, the item it acts on, and the action it runs when its block names none. */
export interface Press {
  block: Block
  item?: Block
  fallback: string
  inputs?: Inputs
}

const dataOf = (block?: Block): Inputs =>
  Object.fromEntries((block?.fields ?? []).filter(({ key }) => key.startsWith('data.')).map((field) => [`openspot.item.${field.key}`, field.value]))

/** The inputs that say which item a call acts on. */
export const itemInputs = (item?: Block): Inputs => (item ? { 'openspot.item': id(item), ...dataOf(item) } : {})

/** The inputs of the call that `press` makes. */
export const inputsOf = ({ block, item, inputs = {} }: Press): Inputs => ({ ...itemInputs(item), ...dataOf(block), ...inputs })

/** The lines of the menu of `item`, or of the spot, on the frame `text`, each with its press. At its `root`, a spot also offers its titled actions that the frame doesn't name. */
export function entriesOf(text: string, toml?: SpotToml, { item, isRoot }: { item?: Block; isRoot: boolean } = { isRoot: false }): { entry: Entry; press: Press }[] {
  const menu = menuOf(text)
  const blocks = (item ? menu.ofItem(item) : menu.ofSpot).map((block) => ({
    entry: { label: labelOf(block), icon: value(block, 'icon'), isBad: toml?.actions[id(block)]?.destructive ?? false },
    press: { block, item, fallback: id(block) },
  }))
  if (item || !toml || !isRoot) return blocks
  const lines = new Set(text.split('\n'))
  const actions = titled(toml).filter(([name]) => !lines.has(`action=${name}`) && !lines.has(`button=${name}`))
  return [...blocks, ...actions.map(([name, { title = name, icon, destructive }]) => ({
    entry: { label: title, icon, isBad: destructive },
    press: { block: { fields: [{ key: 'button', value: name }, { key: 'title', value: title }], children: [] }, fallback: name },
  }))]
}
