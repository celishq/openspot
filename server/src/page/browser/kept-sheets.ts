import { value, values } from '../../frame/blocks.ts'
import { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { Sheet } from '../view.ts'

const nameOf = (spot: string, route: string) => `${spot}\n${route}`

/** How many sheets an answer may carry. */
const CARRIED = 16

/** What each spot last said of itself and showed for each route, so it shows at once when a person comes back. It leaves with the page. */
export class KeptSheets {
  readonly tomls = new Map<string, SpotToml>()
  private readonly frames = new Map<string, Frame>()

  /** The last frame of `sheet` of the spot `spot`, but not for one that opens on a search. */
  of(spot: string, sheet: Sheet): Frame | undefined {
    return sheet.query ? undefined : this.frames.get(nameOf(spot, sheet.route))
  }

  /** Keeps what `sheet` shows, and each sheet that its answer carries for another route. */
  keep(spot: string, { frame, query, route }: Sheet): void {
    const head = frame?.tree.root
    if (!frame || !head) return
    if (!query) this.set(spot, route, frame)
    for (const text of values(head, 'sheet').slice(0, CARRIED)) {
      const carried = new Frame(text)
      const to = carried.tree.root && value(carried.tree.root, 'frame')
      if (to) this.set(spot, to, carried)
    }
  }

  /** A form isn't kept, since it starts empty each time. */
  private set(spot: string, route: string, frame: Frame): void {
    if (!frame.isForm) this.frames.set(nameOf(spot, route), frame)
  }

  /** Forgets every frame, as an action may have changed what any spot shows. */
  forget(): void {
    this.frames.clear()
  }

  /** Forgets all of it, for another person. */
  clear(): void {
    this.forget()
    this.tomls.clear()
  }
}
