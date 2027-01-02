import { type Block, id, labelOf, value } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import type { Action, SpotToml } from '../../spots/spot-toml.ts'
import type { MenuLine, NumberInput } from '../acts/action-menu.ts'
import type { Inputs } from '../remote-spots.ts'
import { titled } from './actions.ts'

/** What a press runs: the block pressed, the item it acts on or the inputs that say which several, and the action it runs when its block names none. */
export interface Press {
  block: Block
  item?: Block
  about?: Inputs
  fallback: string
  inputs?: Inputs
  /** What runs once it's done, and not when it fails or the person leaves its form. */
  next?: () => void
}

/** The `data.` of `block`, each key with its value, or with each of them when it gives several. */
function dataOf(block?: Block): Inputs {
  const keys = new Set((block?.fields ?? []).map(({ key }) => key).filter((key) => key.startsWith('data.')))
  return Object.fromEntries([...keys].map((key) => {
    const all = (block?.fields ?? []).filter((field) => field.key === key).map((field) => field.value)
    return [`openspot.item.${key}`, all.length === 1 ? all[0] : all]
  }))
}

/** The inputs that say which item a call acts on. */
export const itemInputs = (item?: Block): Inputs => (item ? { 'openspot.item': id(item), ...dataOf(item) } : {})

/** The inputs that say which rows an action of a list that takes several acts on: the ids of them all, and what one alone says of itself. */
export const itemsInputs = (rows: Block[]): Inputs => ({ 'openspot.items': rows.map(id), ...(rows.length === 1 ? itemInputs(rows[0]) : {}) })

/** The route or the title `text` of a press on `item`, with each `{data.<key>}` in it as the item gives it. */
export const filled = (text: string, item?: Block) => text.replace(/\{(data\.[\w.-]+)\}/g, (all, key: string) => encodeURIComponent((item && value(item, key)) ?? all))

/** The inputs that say what `press` acts on. */
export const aboutOf = ({ item, about }: Press): Inputs => about ?? itemInputs(item)

/** The inputs of the call that `press` makes. */
export const inputsOf = ({ block, item, about, inputs = {} }: Press): Inputs => ({ ...aboutOf({ block, item, about, fallback: '' }), ...dataOf(block), ...inputs })

/** The number that `action` takes, when it's the only one that it does; it's all of an action that takes nothing else. */
function numberOf(action: Action | undefined, run: (inputs: Inputs, next?: () => void) => void): NumberInput | undefined {
  const inputs = Object.entries(action?.inputs ?? {})
  const numbers = inputs.filter(([, { type }]) => type === 'number')
  if (numbers.length !== 1) return undefined
  const [[name, { pattern, required, default: usual }]] = numbers
  return { pattern, isOnly: inputs.length === 1 && usual === undefined, isRequired: required, run: (value, next) => run({ [name]: value }, next) }
}

/** The menu of `rows`, or of the spot when there are none, on `frame`: a line for each action that every one of them offers. A press names the only row as its item. There, `run` does the press of a line. At its `root`, a spot also offers its titled actions that the frame doesn't name. */
export function menuOf(frame: Frame, toml: SpotToml | undefined, run: (press: Press) => void, { rows = [], isRoot }: { rows?: Block[]; isRoot: boolean }): MenuLine[] {
  const { menu } = frame
  const [item, ...others] = rows
  const shared = item ? menu.ofItem(item).filter((block) => others.every((row) => menu.ofItem(row).includes(block))) : []
  const blocks = (item ? shared : menu.ofSpot).map((block) => {
    const press = { block, item, fallback: id(block) }
    const action = toml?.actions[value(block, 'action') ?? id(block)]
    return { label: labelOf(block), icon: value(block, 'icon'), code: action?.code, isBad: action?.destructive || value(block, 'destructive') === 'true', number: numberOf(action, (inputs, next) => run({ ...press, inputs, next })), run: (next?: () => void) => run({ ...press, next }) }
  })
  if (item || !toml || !isRoot) return blocks
  const actions = titled(toml).filter(([name]) => !frame.offers(name))
  return [...blocks, ...actions.map(([name, { title = name, icon, destructive }]) => ({
    label: title, icon, isBad: destructive,
    run: () => run({ block: { fields: [{ key: 'button', value: name }, { key: 'title', value: title }], children: [] }, fallback: name }),
  }))]
}
