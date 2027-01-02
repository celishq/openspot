import type { RemoteSpot } from '../remote-spot.ts'
import { OWN_SIZES, type OwnSpot } from './own-spot.ts'

type Words = Pick<RemoteSpot, 'id' | 'title' | 'detail' | 'icon' | 'keywords'>

/** What moves, resizes, hides and shows the cards of the board. */
export const EDIT_BOARD: Words = { id: 'openspot.edit-board', title: 'Edit Board', detail: 'Move, resize and hide spots', icon: 'pencil', keywords: ['arrange', 'customize', 'hidden', 'layout', 'reset'] }

/** What changes the ground under the board. */
export const WALLPAPER: Words = { id: 'openspot.wallpaper', title: 'Wallpaper', detail: 'Colors, gradients and photos', icon: 'photo', keywords: ['background', 'color', 'gradient', 'photo', 'picture', 'theme'] }

/** A spot of the page that shows a list beside the board in place of a sheet. */
export class SideListCard implements OwnSpot {
  readonly spot: RemoteSpot
  readonly toml: string
  private readonly show: () => void

  constructor(words: Words, show: () => void) {
    this.spot = { ...words, sizes: OWN_SIZES, isSearched: false }
    this.toml = `title = "${words.title}"\n`
    this.show = show
  }

  press(): boolean {
    this.show()
    return true
  }

  async answer(): Promise<string> {
    return ''
  }
}
