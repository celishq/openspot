import { type Field, fieldOf } from './lines.ts'

/** A run of fields between blank lines, with the blocks it holds, such as the options of a choice. */
export interface Block {
  fields: Field[]
  children: Block[]
}

/** The words of a frame line that names a part. */
export const PART_WORDS = new Set(['text', 'item', 'number', 'series', 'picture', 'icon', 'field', 'choice', 'button', 'items', 'box'])

/** The blocks of a frame's text, as the app reads them. */
export function blocks(text: string): Block[] {
  const read: Block[] = []
  let fields: Field[] | undefined
  for (const raw of text.split('\n')) {
    const line = raw.endsWith('\r') ? raw.slice(0, -1) : raw
    if (line.trim() === '') {
      if (fields) read.push({ fields, children: [] })
      fields = undefined
      continue
    }
    fields ??= []
    const field = fieldOf(line)
    if (field) fields.push(field)
  }
  if (fields) read.push({ fields, children: [] })
  return read.filter((block) => block.fields.length > 0)
}

/** The first non-empty value of a key in a block. */
export const value = (block: Block, key: string) => block.fields.find((field) => field.key === key && field.value !== '')?.value

/** Every non-empty value of a key in a block. */
export const values = (block: Block, key: string) => block.fields.filter((field) => field.key === key && field.value !== '').map((field) => field.value)

const ROLES: Record<string, string> = { list: 'items', peek: 'peek' }

/** The kind of a block as the app reads it: the word it starts with, such as text or button, or for a box with a role, the kind the role names. */
export const word = (block: Block) => {
  const first = block.fields[0]?.key
  return (first === 'box' && ROLES[value(block, 'role') ?? '']) || first
}

/** The id a block gives its part: the value of its first line. */
export const id = (block: Block) => block.fields[0]?.value ?? ''

/** Whether an item is a small heading over the rows that follow it. */
export const isHeading = (block: Block) => value(block, 'variant') === 'heading'

/** The words of the part, the button or the item `block`: its title, or else its id. */
export const labelOf = (block: Block) => value(block, 'title') ?? id(block).charAt(0).toUpperCase() + id(block).slice(1)

/** Whether a block holds another as a part: an option in a choice or a field, a number in a number. */
const takes = (holder: Block, child: Block) =>
  (word(child) === 'option' && (word(holder) === 'choice' || word(holder) === 'field')) || (word(child) === 'number' && word(holder) === 'number')

/** Puts the options of a choice and the parts of a number or a choice inside it, by order or by parent, and peeks inside their item. */
export function grouped(read: Block[]): Block[] {
  const out: Block[] = []
  let holder: number | undefined
  const holders = new Map<string, number>()
  const rows = new Map<string, number>()
  const peeks = new Map<string, number>()
  for (const block of read) {
    const kind = word(block)
    const parent = value(block, 'parent')
    const holds = holder !== undefined ? (word(out[holder]) === 'choice' ? 'option' : 'part') : undefined
    const peekAt = parent !== undefined ? (kind === 'peek' ? rows.get(parent) : peeks.get(parent)) : undefined
    const owner = parent !== undefined ? holders.get(parent) : undefined
    if (owner !== undefined && takes(out[owner], block)) {
      out[owner] = { ...out[owner], children: [...out[owner].children, block] }
    } else if (holder !== undefined && kind === holds) {
      out[holder] = { ...out[holder], children: [...out[holder].children, block] }
    } else if (peekAt !== undefined) {
      out[peekAt] = { ...out[peekAt], children: [...out[peekAt].children, block] }
      if (id(block)) peeks.set(id(block), peekAt)
    } else {
      holder = kind === 'choice' || kind === 'number' ? out.length : undefined
      if ((kind === 'choice' || kind === 'number' || kind === 'field') && id(block)) holders.set(id(block), out.length)
      if (kind === 'item' && id(block)) rows.set(id(block), out.length)
      out.push(block)
    }
  }
  return out
}

/** The id by which a later block changes an earlier one: the id of a part, but not of an option or a part of a number. */
const patchID = (block: Block) => {
  const kind = word(block)
  return kind && id(block) && PART_WORDS.has(kind) ? id(block) : undefined
}

/** One block changed by a later one of the same id: its keys replace the earlier ones, the rest stay. */
function patch(first: Block, next: Block): Block {
  if (word(first) !== word(next)) {
    const kept = first.fields.find((field) => field.key === 'parent')
    return next.fields.some((field) => field.key === 'parent') || !kept ? next : { ...next, fields: [...next.fields, kept] }
  }
  const named = new Set(next.fields.map((field) => field.key))
  const written = new Set<string>()
  const fields: Field[] = []
  for (const field of first.fields) {
    if (!named.has(field.key)) fields.push(field)
    else if (!written.has(field.key)) {
      written.add(field.key)
      fields.push(...next.fields.filter((other) => other.key === field.key))
    }
  }
  fields.push(...next.fields.filter((field) => !written.has(field.key)))
  return { fields, children: next.children.length ? next.children : first.children }
}

/** The blocks with each later block of a known id folded into the first block of that id. */
export function patched(read: Block[]): Block[] {
  const out: Block[] = []
  const places = new Map<string, number>()
  for (const block of read) {
    const key = patchID(block)
    const at = key === undefined ? undefined : places.get(key)
    if (at !== undefined) out[at] = patch(out[at], block)
    else {
      if (key !== undefined) places.set(key, out.length)
      out.push(block)
    }
  }
  return out
}
