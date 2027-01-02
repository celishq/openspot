import type { RemoteSpot } from '../remote-spot.ts'
import { OWN_SIZES, type OwnSpot } from './own-spot.ts'

/** The spot that moves, resizes, hides and shows the cards of the board. */
export class EditBoard implements OwnSpot {
  readonly spot: RemoteSpot = { id: 'openspot.edit-board', title: 'Edit Board', detail: 'Move, resize and hide spots', icon: 'pencil', sizes: OWN_SIZES, isSearched: false, keywords: ['arrange', 'customize', 'hidden', 'layout', 'reset'] }
  readonly toml = 'title = "Edit Board"\n'
  private readonly edit: () => void

  constructor(edit: () => void) {
    this.edit = edit
  }

  press(): boolean {
    this.edit()
    return true
  }

  async answer(): Promise<string> {
    return ''
  }
}
