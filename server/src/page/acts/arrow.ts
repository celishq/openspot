/** A press of an arrow key: its direction, whether it moves what is chosen, and whether the key is held. */
export interface Arrow {
  dx: number
  dy: number
  isMove: boolean
  isRepeat: boolean
}

/** The line that `arrow` leads to from the one `at` among `count`, as in the app: past an end it is the other one, unless the key is held. */
export function lineAfter(at: number, { dy, isRepeat }: Pick<Arrow, 'dy' | 'isRepeat'>, count: number): number {
  const to = at + dy
  if (to >= 0 && to < count) return to
  return isRepeat ? at : to < 0 ? count - 1 : 0
}
