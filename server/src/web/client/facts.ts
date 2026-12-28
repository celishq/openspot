import { parse } from 'smol-toml'
import { written } from '../../frame/lines.ts'

/** What the page needs to know of an action: its words, and what a press of it says and waits for. */
export type Action = { title?: string; detail?: string; icon?: string; confirm?: string; destructive?: boolean; inputs?: Record<string, unknown> }

/** What the served `spot.toml` of a spot says of its words, its actions and the events it hears. */
export type Facts = { title: string; detail?: string; actions: Record<string, Action>; hears: string[] }

const isTable = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** The facts of the spot `id` that its `spot.toml`, `text`, holds. */
export function factsOf(id: string, text: string): Facts {
  const { title, detail, actions, on } = parse(text)
  const table = isTable(actions) ? Object.entries(actions).map(([name, action]) => [name, isTable(action) ? action : {}] as const) : []
  return {
    title: typeof title === 'string' ? title : id,
    detail: typeof detail === 'string' ? detail : undefined,
    actions: Object.fromEntries(table) as Record<string, Action>,
    hears: isTable(on) ? Object.keys(on) : [],
  }
}

const needsInput = ({ inputs = {} }: Action) => Object.values(inputs).some((input) => isTable(input) && input.required === true && input.default === undefined)

/** The titled actions of a spot that a press can run, since they need no input. */
export const titled = ({ actions }: Facts) => Object.entries(actions).filter(([, action]) => action.title && !needsInput(action))

/** The sheet of a spot that prints none: an item for each of its titled actions. */
export const actionsSheet = (facts: Facts) =>
  ['frame=\n', ...titled(facts).map(([name, { title, detail, icon }]) =>
    Object.entries({ item: name, title, detail, icon, action: name }).filter(([, value]) => value).map(([key, value]) => `${key}=${written(value)}\n`).join(''))].join('\n')
