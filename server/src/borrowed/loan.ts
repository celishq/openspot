import { type Block, blocks, id, value, values, word } from '../frame/blocks.ts'
import { commandOf } from '../frame/command.ts'
import { type Field, linesOf } from '../frame/lines.ts'
import { ITEMS, PARTS, type SpotToml } from '../spots/spot-toml.ts'
import { decoded, guestRoute } from './guest-route.ts'

/** What stands between the name of a spot, that of its action and the key of what it's about, on the sheet of another. */
const NAMED = '--'

/** The entity that something is about: its field, such as `entity.customer`, and its key. */
export type About = { field: string; key: string }

const quoted = (text: string) => `"${text.replace(/[\\"]/g, '\\$&')}"`

/** The command that opens the sheet of `route`. */
export const pushed = (route: string, { title, query, replaces }: { title?: string; query?: string; replaces?: boolean } = {}) =>
  `route push ${quoted(route)}${title === undefined ? '' : ` --title ${quoted(title)}`}${query === undefined ? '' : ` --query ${quoted(query)}`}${replaces ? ' --replace' : ''}`

/** The blocks of one spot on the sheets of another: each name of an action and each route says whose it is, so a press finds its way back. */
export class Loan {
  readonly owner: string
  private readonly toml: SpotToml

  constructor(owner: string, toml: SpotToml) {
    this.owner = owner
    this.toml = toml
  }

  /** The owner and its action that `word` names, when it names one of another spot, with the key that a form of it is about. */
  static read(word: string): { owner: string; action: string; key?: string } | undefined {
    const [owner, action, ...rest] = word.split(NAMED)
    return owner && action ? { owner, action, ...(rest.length ? { key: decoded(rest.join(NAMED)) } : {}) } : undefined
  }

  /** The name of its action, or of its item, here; one that another spot lent to it stays. */
  named(name: string): string {
    return name.includes(NAMED) ? name : `${this.owner}${NAMED}${name}`
  }

  /** The blocks of the frame `text`, as they stand here; each says what it is about, when that is `about`. */
  lent(text: string, about?: About): Block[] {
    const read = blocks(text)
    const form = read[0]?.fields[0].key === 'form' ? id(read[0]) : undefined
    return read.map((block) => {
      const given = this.given(block)
      if (!about) return given
      const [first, ...rest] = given.fields
      if (form && id(block) === form) return { ...given, fields: [{ ...first, value: `${first.value}${NAMED}${encodeURIComponent(about.key)}` }, ...rest] }
      const field = `data.${about.field}`
      return ['item', 'button'].includes(word(block)) && value(block, field) === undefined ? { ...given, fields: [...given.fields, { key: field, value: about.key }] } : given
    })
  }

  private given(block: Block): Block {
    const kind = word(block)
    const isAct = kind === 'button' || kind === 'form'
    const [first, ...rest] = block.fields
    const fields = [isAct && first.value ? { ...first, value: this.named(first.value) } : first, ...rest].map((field) => this.said(field))
    const action = isAct ? this.toml.actions[id(block)] : undefined
    const more = [
      ...(action?.confirm !== undefined && !values(block, 'confirm').length ? [{ key: 'confirm', value: action.confirm }] : []),
      ...(action?.destructive && kind === 'button' ? [{ key: 'destructive', value: 'true' }] : []),
      ...(kind === 'button' && !values(block, 'close').length ? [{ key: 'close', value: 'false' }] : []),
    ]
    return { ...block, fields: [...fields, ...more] }
  }

  private said(field: Field): Field {
    if (field.key === 'hides' || field.key === 'new') return { ...field, value: this.named(field.value) }
    if (field.key !== 'action') return field
    const command = commandOf(field.value)
    if (command.does === 'run') return { ...field, value: this.named(command.action) }
    return command.does === 'push' ? { ...field, value: pushed(guestRoute(this.owner, command.route), command) } : field
  }

  /** The `fields` of a call as the owner reads them: on its own sheet `route`, with its own names of the items, and with the inputs `more`. */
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

/** `read` with the lines `more`, each under its key. */
export const withLines = (read: Block, more: Record<string, string | string[]>): Block => ({ ...read, fields: [...read.fields, ...Object.entries(more).flatMap(([key, value]) => [value].flat().map((each) => ({ key, value: each })))] })

/** A block that starts with the line `kind`, with each value of `more` that there is. */
export const block = (kind: string, name: string, more: Record<string, string | string[] | undefined> = {}): Block =>
  withLines({ fields: [{ key: kind, value: name }], children: [] }, Object.fromEntries(Object.entries(more).filter((pair): pair is [string, string | string[]] => pair[1] !== undefined)))
