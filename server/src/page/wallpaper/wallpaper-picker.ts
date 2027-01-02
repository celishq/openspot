import { messageOf } from '../message.ts'
import type { Page } from '../page.ts'
import { photoOf } from './photo-of.ts'
import type { Wallpaper } from './wallpaper.ts'
import { Wallpapers } from './wallpapers.ts'

/** The wallpaper of the page: what a person chooses or adds, and what lies under the spots. */
export class WallpaperPicker {
  private readonly page: Page
  private all = new Wallpapers('')
  private painted?: Wallpaper

  constructor(page: Page) {
    this.page = page
  }

  /** Takes up the wallpapers of `person`. */
  read(person: string): void {
    this.all = new Wallpapers(person)
    this.page.state.wallpapers = this.all
  }

  /** Puts the chosen one under the spots, and none under the door, which doesn't know yet who comes. */
  paint(): void {
    const chosen = this.page.state.screen === 'spots' ? this.all.chosen : undefined
    if (chosen === this.painted) return
    this.painted = chosen
    document.documentElement.classList.toggle('w-walled', chosen !== undefined)
    document.body.style.background = chosen?.background ?? ''
  }

  choose(id: string): void {
    this.all.choose(id)
    this.page.draw()
  }

  addColor(color: string): void {
    this.all.color.take(color)
    this.choose(this.all.color.wallpaper?.id ?? '')
  }

  /** Takes the photo of `file`, which never leaves the browser, and says when it can't be read or kept. */
  async addPhoto(file: File): Promise<void> {
    const { all } = this
    try {
      const url = await photoOf(file)
      if (!all.photo.take(url)) this.page.toasts.show({ words: 'This browser has no room to keep your photo, so it stays only until you close the page.', isBad: true })
      all.choose(all.photo.wallpaper?.id)
    } catch (error) {
      this.page.toasts.show({ words: messageOf(error), isBad: true })
    }
    this.page.draw()
  }

  removePhoto(): void {
    const { photo, chosen } = this.all
    const isChosen = chosen !== undefined && chosen === photo.wallpaper
    photo.remove()
    if (isChosen) this.all.choose()
    this.page.draw()
  }
}
