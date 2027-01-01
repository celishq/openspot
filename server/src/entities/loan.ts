import { type Block, blocks, id, values, word } from '../frame/blocks.ts'
import { commandOf } from '../frame/command.ts'
import { type Field, linesOf } from '../frame/lines.ts'
import { ITEMS, PARTS, type SpotToml } from '../spots/spot-toml.ts'

/** What stands between the name of a spot and that of its action, on the sheet of another. */
export const NAMED = '--'

const quoted = (text: string) => `"${text.replace(/[\\"]/g, '\\$&')}"`

/** The command that opens the sheet of `route`. */
export const pushed = (route: string, { title, query, replaces }: { title?: string; query?: string; replaces?: boolean } = {}) =>
  `route push ${quoted(route)}${title === undefined ? '' : ` --title ${quoted(title)}`}${query === undefined ? '' : ` --query ${quoted(query)}`}${replaces ? ' --replace' : ''}`

/** The blocks of one spot on the sheets of another: each name of an action and each route says whose it is, so a press finds its way back. */
export class Loan {
  readonly owner: string
  /** The route that opens a sheet of the owner here. */
  private readonly route: (inner: string) => string
  private readonly toml?: SpotToml

  constructor(owner: string, route: (inner: string) => string, toml?: SpotToml) {
    this.owner = owner
    this.route = route
    this.toml = toml
  }

  /** The owner and its action that `word` names, when it names one of another spot. */
  static read(word: string): { owner: string; action: string } | undefined {
    const at = word.indexOf(NAMED)
    return at > 0 ? { owner: word.slice(0, at), action: word.slice(at + NAMED.length) } : undefined
  }

  named(name: string): string {
    return `${this.owner}${NAMED}${name}`
  }

  /** The blocks of the frame `text`, as they stand here. */
  lent(text: string): Block[] {
    return blocks(text).map((block) => this.given(block))
  }

  private given(block: Block): Block {
    const kind = word(block)
    const isAct = kind === 'button' || kind === 'form'
    const [first, ...rest] = block.fields
    const fields = [isAct && first.value ? { ...first, value: this.named(first.value) } : first, ...rest].map((field) => this.said(field))
    const action = isAct ? this.toml?.actions[id(block)] : undefined
    const more = [
      ...(action?.confirm !== undefined && !values(block, 'confirm').length ? [{ key: 'confirm', value: action.confirm }] : []),
      ...(action?.destructive && kind === 'button' ? [{ key: 'destructive', value: 'true' }] : []),
    ]
    return { ...block, fields: [...fields, ...more] }
  }

  private said(field: Field): Field {
    if (field.key === 'hides' || field.key === 'new') return { ...field, value: this.named(field.value) }
    if (field.key !== 'action') return field
    const command = commandOf(field.value)
    if (command.does === 'run') return { ...field, value: this.named(command.action) }
    return command.does === 'push' ? { ...field, value: pushed(this.route(command.route), command) } : field
  }

  /** The `fields` of a call as the owner reads them: on its own sheet `route`, with its own names of the items, and with `more`. */
  returned(fields: Field[], action: string, route: string, more: Record<string, string> = {}): Field[] {
    const mine = `${this.owner}${NAMED}`
    const kept = fields.filter(({ key }) => !['arg', 'input.openspot.route', `input.${PARTS}`].includes(key) && !Object.hasOwn(more, key.replace(/^input\./, '')))
    return [
      { key: 'arg', value: action },
      ...kept.map((field) => (['input.openspot.item', `input.${ITEMS}`].includes(field.key) && field.value.startsWith(mine) ? { ...field, value: field.value.slice(mine.length) } : field)),
      ...(route ? [{ key: 'input.openspot.route', value: route }] : []),
      ...Object.entries(more).map(([key, value]) => ({ key: `input.${key}`, value })),
    ]
  }
}

/** The text of a frame of `read`. */
export const textOf = (read: Block[]) => read.map(({ fields }) => linesOf(fields)).join('\n')

/** A block that starts with the line `kind`, with each value of `more` that there is. */
export const block = (kind: string, name: string, more: Record<string, string | string[] | undefined> = {}): Block => ({
  fields: [{ key: kind, value: name }, ...Object.entries(more).flatMap(([key, value]) => (value === undefined ? [] : [value].flat().map((each) => ({ key, value: each }))))],
  children: [],
})
