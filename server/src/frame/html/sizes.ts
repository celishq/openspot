/** The lengths that a frame is laid out by, in points, as frame.css also states each as --f-<name>. */
const LENGTHS = { cell: 64, 'column-gap': 11, 'row-gap': 12, padding: 13, 'control-padding': 7, 'glyph-inset': 9, row: 40, 'card-radius': 26, part: 6, group: 24 }

/** The length of a name, such as `cell`, in points. */
export const lengthOf = (name: keyof typeof LENGTHS): number => LENGTHS[name]

/** Every name that has a length. */
export const LENGTH_NAMES = Object.keys(LENGTHS) as (keyof typeof LENGTHS)[]

export const CELL = lengthOf('cell')
export const PADDING = lengthOf('padding')
export const GLYPH_INSET = lengthOf('glyph-inset')
export const LIST_ROW = lengthOf('row')
export const CARD_RADIUS = lengthOf('card-radius')
