import { kept } from '../kept.ts'
import { ALL, type Wallpaper } from './wallpaper.ts'

const CHOSEN = 'openspot.wallpaper'
const COLOR = 'openspot.wallpaper.color'
const PHOTO = 'openspot.wallpaper.photo'

/** The wallpapers that a person adds: each has one place, which the next one takes. */
export const OWN = { color: 'own-color', photo: 'own-photo' }

const isColor = (text: string | null): text is string => /^#[0-9a-f]{6}$/i.test(text ?? '')
const isPhoto = (text: string | null): text is string => /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(text ?? '')

/** The wallpaper that a person chose in this browser, and those that they added to the ones of the page. */
export class Wallpapers {
  private name = kept.read(CHOSEN) ?? undefined
  color?: Wallpaper
  photo?: Wallpaper

  constructor() {
    const [color, photo] = [kept.read(COLOR), kept.read(PHOTO)]
    if (isColor(color)) this.color = { id: OWN.color, title: 'Your color', background: color }
    if (isPhoto(photo)) this.photo = { id: OWN.photo, title: 'Your photo', background: `url("${photo}") center / cover` }
  }

  /** The chosen one; none for the page's own flat ground. */
  get chosen(): Wallpaper | undefined {
    return [...ALL, this.color, this.photo].find((each) => each !== undefined && each.id === this.name)
  }

  /** Chooses the one named `id`, or none. */
  choose(id?: string): void {
    this.name = id || undefined
    kept.write(CHOSEN, this.name)
  }

  addColor(background: string): void {
    this.color = { id: OWN.color, title: 'Your color', background }
    kept.write(COLOR, background)
    this.choose(OWN.color)
  }

  /** Takes the photo at the address `url`; whether the browser has room to keep it. */
  addPhoto(url: string): boolean {
    this.photo = { id: OWN.photo, title: 'Your photo', background: `url("${url}") center / cover` }
    kept.write(PHOTO, url)
    this.choose(OWN.photo)
    return kept.read(PHOTO) === url
  }

  removePhoto(): void {
    this.photo = undefined
    kept.write(PHOTO, undefined)
    if (this.name === OWN.photo) this.choose()
  }
}
