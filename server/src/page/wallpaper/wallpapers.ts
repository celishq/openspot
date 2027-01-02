import { kept } from '../kept.ts'
import { OwnWallpaper } from './own-wallpaper.ts'
import { ALL, type Wallpaper } from './wallpaper.ts'

/** The wallpapers that `person` may choose from in this browser: those of the page and their own, and which one they chose. */
export class Wallpapers {
  readonly color: OwnWallpaper
  readonly photo: OwnWallpaper
  private readonly name: string
  private id?: string

  constructor(person: string) {
    this.name = `openspot.wallpaper.${person}`
    this.id = kept.read(this.name) ?? undefined
    this.color = OwnWallpaper.color(person)
    this.photo = OwnWallpaper.photo(person)
  }

  /** The chosen one; none for the page's own flat ground. */
  get chosen(): Wallpaper | undefined {
    return [...ALL, this.color.wallpaper, this.photo.wallpaper].find((each) => each !== undefined && each.id === this.id)
  }

  /** Chooses the one named `id`, or none. */
  choose(id?: string): void {
    this.id = id || undefined
    kept.write(this.name, this.id)
  }
}
