/** A point of the window. */
export type Point = { x: number; y: number }

type Size = { width: number; height: number }
type Box = Point & Size

/** Where a menu lies: its left edge, the edge that stays as its lines change, the top or else the bottom of the window, and the side of it that it grows from. */
export interface MenuPlace {
  x: number
  top?: number
  bottom?: number
  side: 'left' | 'right'
}

/** How far a menu is from what it acts on, and from the edges of the window, in points. */
const GAP = 8

/** Where a menu of `size` opens in a window of `room`, by the rules of the app: under `of`, or over it when only that has room, and from the pointer when it was asked for there. */
export function menuPlace(of: Box, { width, height }: Size, room: Size, pointer?: Point): MenuPlace {
  const [under, over] = [of.y + of.height + GAP, of.y - GAP - height]
  const isUnder = under + height <= room.height - GAP
  const isOver = !isUnder && over >= GAP
  const isOnLeft = pointer ? pointer.x + width <= room.width - GAP : of.x + of.width / 2 <= room.width / 2 + 1
  const start = pointer?.x ?? (isOnLeft ? of.x : of.x + of.width)
  const x = Math.max(GAP, Math.min(isOnLeft ? start : start - width, room.width - width - GAP))
  const side = isOnLeft ? 'left' : 'right'
  if (isOver) return { x, bottom: room.height - of.y + GAP, side }
  const top = isUnder ? under : (pointer?.y ?? under)
  return { x, top: Math.max(GAP, Math.min(top, room.height - height - GAP)), side }
}
