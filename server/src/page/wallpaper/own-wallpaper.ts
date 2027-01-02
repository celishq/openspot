import { kept } from '../kept.ts'
import type { Wallpaper } from './wallpaper.ts'

/** What tells one kind of own wallpaper from the other: which texts it takes, and how it draws one. */
interface Kind {
  id: string
  title: string
  takes: RegExp
  draws: (text: string) => string
}

const COLOR: Kind = { id: 'own-color', title: 'Your color', takes: /^#[0-9a-f]{6}$/i, draws: (color) => color }
const PHOTO: Kind = { id: 'own-photo', title: 'Your photo', takes: /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/, draws: (url) => `url("${url}") center / cover` }

/** A wallpaper that a person adds, a color or a photo. It has one place in this browser, which the next one takes. */
export class OwnWallpaper {
  /** What to draw, once the person added one. */
  wallpaper?: Wallpaper
  private readonly kind: Kind
  private readonly name: string

  private constructor(kind: Kind, person: string) {
    this.kind = kind
    this.name = `openspot.wallpaper.${kind.id}.${person}`
    const text = kept.read(this.name)
    if (text !== null && kind.takes.test(text)) this.wallpaper = this.drawn(text)
  }

  static color(person: string): OwnWallpaper {
    return new OwnWallpaper(COLOR, person)
  }

  static photo(person: string): OwnWallpaper {
    return new OwnWallpaper(PHOTO, person)
  }

  /** Takes `text` in place of the one before; whether the browser has room to keep it. Without room, it keeps neither. */
  take(text: string): boolean {
    this.wallpaper = this.drawn(text)
    if (kept.write(this.name, text)) return true
    kept.write(this.name, undefined)
    return false
  }

  remove(): void {
    this.wallpaper = undefined
    kept.write(this.name, undefined)
  }

  private drawn(text: string): Wallpaper {
    const { id, title, draws } = this.kind
    return { id, title, background: draws(text) }
  }
}
