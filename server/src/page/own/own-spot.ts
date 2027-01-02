import type { Size } from '../../frame/html/card.ts'
import type { RemoteSpot } from '../remote-spot.ts'

/** The sizes of the card of a spot of the page, its own first. */
export const OWN_SIZES: Size[] = ['small', 'wide', 'square', 'strip', 'large']

/** A spot that the page runs itself, with no call to the server. It stands on the board as any other. */
export interface OwnSpot {
  /** What the board shows of it now. */
  readonly spot: RemoteSpot
  readonly toml: string
  /** Opens it, when it has no sheet of its own to show now; whether it did. */
  press: () => boolean
  /** The frame or the output that `word` answers. */
  answer: (word: string) => Promise<string>
}
