import type { Frame } from '../../frame/frame.ts'
import type { SpotToml } from '../../spots/spot-toml.ts'
import type { Sheet } from '../view.ts'

const nameOf = (spot: string, { route }: Sheet) => `${spot}\n${route}`

/** What each spot last said of itself and showed for each route, so it shows at once when a person comes back. It leaves with the page. */
export class KeptSheets {
  readonly tomls = new Map<string, SpotToml>()
  private readonly frames = new Map<string, Frame>()

  /** The last frame of `sheet` of the spot `spot`, but not for one that opens on a search. */
  of(spot: string, sheet: Sheet): Frame | undefined {
    return sheet.query ? undefined : this.frames.get(nameOf(spot, sheet))
  }

  /** Keeps what `sheet` shows, but not a form, which starts empty each time. */
  keep(spot: string, sheet: Sheet): void {
    if (sheet.frame && !sheet.frame.isForm && !sheet.query) this.frames.set(nameOf(spot, sheet), sheet.frame)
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
