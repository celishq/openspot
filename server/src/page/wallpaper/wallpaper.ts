/** What lies under the board: its name, and the CSS background that draws it. */
export interface Wallpaper {
  id: string
  title: string
  background: string
}

const color = (id: string, title: string, background: string): Wallpaper => ({ id, title, background })
const gradient = (id: string, title: string, ...stops: string[]): Wallpaper => ({ id, title, background: `linear-gradient(160deg, ${stops.join(', ')})` })
/** A photo over the colour that stands for it until it comes. */
const photo = (id: string, title: string, ground: string): Wallpaper => ({ id, title, background: `url("/wallpapers/${id}.webp") center / cover, ${ground}` })

/** The wallpapers that come with the page. */
export const WALLPAPERS = {
  colors: [color('sand', 'Sand', '#cdbb9c'), color('clay', 'Clay', '#a9654c'), color('rose', 'Rose', '#b97f8a'), color('plum', 'Plum', '#59405f'), color('navy', 'Navy', '#26385c'), color('teal', 'Teal', '#2f6b70'), color('moss', 'Moss', '#5d6f4e')],
  gradients: [
    gradient('dawn', 'Dawn', '#f3c6a5', '#d98a94', '#6b5b95'), gradient('lagoon', 'Lagoon', '#8fd3c8', '#3b8ea5', '#1f3b63'), gradient('dusk', 'Dusk', '#2b2f5b', '#7a4b82', '#e0876a'),
    gradient('meadow', 'Meadow', '#dbe6a8', '#7fb089', '#2f6b64'), gradient('ember', 'Ember', '#3a1c2b', '#9c3f3b', '#e59a4f'), gradient('mist', 'Mist', '#e4e8ee', '#b3bfd0', '#7d8ca6'),
  ],
  photos: [photo('mountain', 'Mountain', '#1c2626'), photo('forest', 'Forest', '#483c2c'), photo('shore', 'Shore', '#6f6e60'), photo('circuit', 'Circuit', '#391c1e')],
} satisfies Record<string, Wallpaper[]>

export const ALL = Object.values(WALLPAPERS).flat()
