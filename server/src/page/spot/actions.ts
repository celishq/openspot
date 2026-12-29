import { Frame } from '../../frame/frame.ts'
import { frameOf } from '../../frame/lines.ts'
import type { Action, SpotToml } from '../../spots/spot-toml.ts'

const needsInput = ({ inputs }: Action) => Object.values(inputs).some((input) => input.required && input.default === undefined)

/** The titled actions of a spot that a press can run, since they need no input. */
export const titled = ({ actions }: SpotToml) => Object.entries(actions).filter(([, action]) => action.title && !needsInput(action))

/** The sheet of a spot that prints none: an item for each of its titled actions. */
export const actionsSheet = (toml: SpotToml) =>
  new Frame(frameOf([{ frame: '' }, ...titled(toml).map(([name, { title, detail, icon }]) => ({ item: name, title, detail, icon, action: name }))]))
