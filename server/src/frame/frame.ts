import { type Block, blocks, grouped, id, isHeading, PART_WORDS, patched, value, values, word } from './blocks.ts'
import { Columns } from './columns.ts'
import { counted, countsDown } from './countdown.ts'
import { linesOf } from './lines.ts'
import { type SheetWidth, sheetWidthOf, WIDTHS } from './sheet-width.ts'
import { type Menu, menuOf } from './menu.ts'
import { resolved } from './style.ts'
import { type Tree, treeOf } from './tree.ts'

/** The words of a block that a page draws, or that draw nothing. */
const DRAWN = new Set([...PART_WORDS, 'frame', 'form', 'error', 'out', 'option', 'part', 'peek', 'end', 'call', 'link'])

/** A frame that a page shows, read once: its parts, its menus, and what it asks of the page. */
export class Frame {
  readonly tree: Tree
  /** The tree with the views that only the Mac app draws, each in its place, as a sheet lays them out. */
  readonly laid: Tree
  readonly menu: Menu
  /** The columns of its list, when that names some and isn't a part of a wider layout. */
  readonly columns?: Columns
  /** Whether a press of a row of its list selects it, for an action on several. */
  readonly selects: boolean
  /** How wide it asks its sheet to be. */
  readonly width?: SheetWidth
  /** What it says that no page knows, each as a sentence for its author; the page shows it without. */
  readonly mistakes: string[]
  /** Whether a part of it counts down. */
  readonly countsDown: boolean
  private readonly text: string
  private readonly read: Block[]

  constructor(text: string) {
    this.text = text
    this.read = blocks(text)
    const whole = patched(grouped(this.read))
    const views = this.read.map(word).filter((kind) => !DRAWN.has(kind) && !kind.startsWith('out.'))
    this.tree = treeOf(whole, [])
    this.laid = views.length ? treeOf(whole, views) : this.tree
    this.menu = menuOf(whole, this.tree)
    const list = [...this.tree.nodes.values()].find(({ kind }) => kind === 'items')
    const columns = list && list.parent === undefined ? new Columns(list.block) : undefined
    this.columns = columns?.all.length ? columns : undefined
    const [select, pin, width] = [list && value(list.block, 'select'), list && value(list.block, 'pin'), this.tree.root && value(this.tree.root, 'width')]
    const isGrid = list !== undefined && resolved(list.style, new Set(['sheet'])).arrangement === 'grid'
    this.selects = select === 'many' && !isGrid
    this.width = sheetWidthOf(width)
    this.mistakes = [
      ...(select && select !== 'many' ? [`select takes many, and got ${select}.`] : []),
      ...(select === 'many' && isGrid ? ['select needs a list with no grid, whose items can show a circle.'] : []),
      ...(pin && !columns?.pinned ? [`pin takes the key of a column of the list, and got ${pin}.`] : []),
      ...(width && this.width === undefined ? [`width takes ${WIDTHS}, and got ${width}.`] : []),
    ]
    this.countsDown = countsDown(this.read)
  }

  /** Whether it says the same as `other`. */
  equals(other?: Frame): boolean {
    return this.text === other?.text
  }

  /** Whether it's a form, which a person fills in and saves. */
  get isForm(): boolean {
    return this.tree.root?.fields[0].key === 'form'
  }

  /** Whether it has a search field, which the page draws as its own. */
  get searches(): boolean {
    return this.holds('variant', 'search')
  }

  /** Whether a button or a press of it runs `action`. */
  offers(action: string): boolean {
    return this.holds('action', action) || this.holds('button', action)
  }

  /** The rows of its list that a person may select. */
  get selectable(): Block[] {
    return this.selects ? this.tree.rows.map(({ block }) => block).filter((block) => word(block) === 'item' && value(block, 'selectable') !== 'false' && !isHeading(block) && !value(block, 'pin')) : []
  }

  /** The buttons of the spot that stand at the foot of a sheet, besides its menu. */
  get footButtons(): Block[] {
    return this.menu.ofSpot.filter((block) => value(block, 'pin') === 'bottom')
  }

  /** The row, the part or the button of the spot `name`, if it has one. */
  find(name: string): Block | undefined {
    return this.tree.rows.find(({ block }) => id(block) === name)?.block ?? this.tree.nodes.get(name)?.block ?? this.menu.ofSpot.find((block) => id(block) === name)
  }

  /** It with the rows of the frame `text` after its own, in its list. */
  withRows(text: string): Frame {
    const list = this.read.find((block) => word(block) === 'items')
    const next = blocks(text).filter((block) => word(block) !== 'frame')
    const joined = next.map(({ fields }) => (list && fields[0].key === 'item' && !fields.some(({ key }) => key === 'parent') ? [...fields, { key: 'parent', value: id(list) }] : fields))
    return joined.length ? new Frame(`${this.text.trimEnd()}\n\n${joined.map(linesOf).join('\n')}`) : this
  }

  /** The frame with what the newer one `text` says of its blocks and with its new ones, until the rest of that has come: a row still offers what it did. */
  refreshed(text: string): Frame {
    const known = new Set(this.read.map(id))
    const next = blocks(text).filter((block) => word(block) !== 'frame' && value(block, 'loading') !== 'true')
    return new Frame(`${this.text.trimEnd()}\n\n${next.map((block) => linesOf(known.has(id(block)) ? block.fields.filter(({ key }) => key !== 'hides') : block.fields)).join('\n')}`)
  }

  /** The frame as it stands at `now`, in milliseconds, with the time left in each part that counts down. */
  at(now: number): Frame {
    return this.countsDown ? new Frame(counted(this.text, now)) : this
  }

  private holds(key: string, held: string): boolean {
    return this.read.some((block) => values(block, key).includes(held))
  }
}
