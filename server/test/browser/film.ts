export type Box = { x: number; y: number; width: number; height: number }

/** What `FILM` adds to the window of a page. */
export interface Film {
  /** Where the glass of the sheet that `at` holds or lies in is seen: where all its panes lie over each other. */
  glass: (at: string) => Box | undefined
  /** What `look` sees at each of `shares` of the way of all that moves in what `within` matches, which then goes on from where it was. */
  film: <Seen>(within: string, shares: number[], look: () => Seen) => Seen[]
}

/** The script of a page that films its motions, however few frames this computer draws. */
export const FILM = `window.glass = (at) => {
  const wrap = document.querySelector(at)?.closest('.w-glass')
  const boxes = [...(wrap?.querySelectorAll('.w-pane') ?? [])].map((pane) => pane.getBoundingClientRect())
  if (!boxes.length) return undefined
  const [x, y] = [Math.max(...boxes.map((box) => box.x)), Math.max(...boxes.map((box) => box.y))]
  return { x, y, width: Math.min(...boxes.map((box) => box.right)) - x, height: Math.min(...boxes.map((box) => box.bottom)) - y }
}
window.film = (within, shares, look) => {
  const motions = document.getAnimations().filter(({ effect }) => effect.target.closest(within)).map((motion) => ({ motion, began: motion.currentTime ?? 0 }))
  if (!motions.length) throw new Error('Nothing moves in ' + within)
  const end = Math.max(...motions.map(({ motion }) => motion.effect.getComputedTiming().endTime))
  for (const { motion } of motions) motion.pause()
  const seen = shares.map((share) => {
    for (const { motion } of motions) motion.currentTime = end * share
    return look()
  })
  for (const { motion, began } of motions) {
    motion.currentTime = began
    motion.play()
  }
  return seen
}`
