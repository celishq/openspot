import type { Block } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import { Latest } from '../latest.ts'

/** One sheet of the open spot: the route that `show` prints it for, or the form that an action asked with, and what the person typed there. */
export interface Sheet {
  id: number
  route: string
  title?: string
  frame?: Frame
  item?: Block
  query: string
  typed: Record<string, string[]>
  error?: string
  /** The name of the row or the button that a person last had here. */
  chosen?: string
  asks: Latest
}

/** Counts the sheets of every spot, so a sheet of one never passes for one of another. */
let count = 0

/** A new sheet, not in a flow yet. */
export const sheetOf = (given: Partial<Sheet> & { route: string }): Sheet => ({ id: ++count, query: '', typed: {}, asks: new Latest(), ...given })
