import { type Block, id, labelOf, value } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { MenuLine } from '../acts/menu.ts'
import type { Inputs } from '../remote-spots.ts'
import { titled } from './actions.ts'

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

/** The menu of `item`, or of the spot, on `frame`, where `run` does the press of a line. At its `root`, a spot also offers its titled actions that the frame doesn't name. */
export function menuOf(frame: Frame, toml: SpotToml | undefined, run: (press: Press) => void, { item, isRoot }: { item?: Block; isRoot: boolean }): MenuLine[] {
  const { menu } = frame
  const blocks = (item ? menu.ofItem(item) : menu.ofSpot).map((block) => ({
    label: labelOf(block), icon: value(block, 'icon'), isBad: toml?.actions[id(block)]?.destructive,
    run: () => run({ block, item, fallback: id(block) }),
  }))
  if (item || !toml || !isRoot) return blocks
  const actions = titled(toml).filter(([name]) => !frame.offers(name))
  return [...blocks, ...actions.map(([name, { title = name, icon, destructive }]) => ({
    label: title, icon, isBad: destructive,
    run: () => run({ block: { fields: [{ key: 'button', value: name }, { key: 'title', value: title }], children: [] }, fallback: name }),
  }))]
}
