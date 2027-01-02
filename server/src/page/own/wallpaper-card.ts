import type { RemoteSpot } from '../remote-spot.ts'
import { OWN_SIZES, type OwnSpot } from './own-spot.ts'

/** The spot that changes what lies under the board. */
export class WallpaperCard implements OwnSpot {
  readonly spot: RemoteSpot = { id: 'openspot.wallpaper', title: 'Wallpaper', detail: 'Colors, gradients and photos', icon: 'photo', sizes: OWN_SIZES, isSearched: false, keywords: ['background', 'color', 'gradient', 'photo', 'picture', 'theme'] }
  readonly toml = 'title = "Wallpaper"\n'
  private readonly show: () => void

  constructor(show: () => void) {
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
