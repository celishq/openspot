import type { Block } from '../../frame/blocks.ts'
import type { Frame } from '../../frame/frame.ts'
import { SEARCH } from '../../spots/spot-toml.ts'
import type { LiveBoard } from '../board/live-board.ts'
import type { Spot } from '../board/spot.ts'
import type { Drawn, RemoteSpots } from '../remote-spots.ts'
import { keysOf, type Results, sizeOf } from './results.ts'
import { soon } from '../soon.ts'

/** How long a person stops typing before the spots are asked, and how long the first of them may take to show together, in milliseconds. */
const PAUSE = 150
const TOGETHER = 150

/** The fewest letters that the spots are asked for. */
const LEAST = 2

/** The search of the board: what a person typed, and what each spot finds for it. */
export class LiveSearch {
  query = ''
  private answers?: Record<string, Drawn>
  /** The text that `answers` are for. */
  private answered = ''
  private readonly whole = new Set<string>()
  /** Counts the texts, so an answer to an older one never shows. */
  private turn = 0
  private typing?: ReturnType<typeof setTimeout>
  private readonly remote: RemoteSpots
  private readonly board: LiveBoard
  /** The result that a person went to with the arrows, if they did. */
  private picked?: string
  private readonly draw: () => void

  constructor(remote: RemoteSpots, board: LiveBoard, draw: () => void) {
    this.remote = remote
    this.board = board
    this.draw = draw
  }

  /** What shows in place of the board at `now`, or nothing until there is something to show. */
  results(now: number): Results | undefined {
    const query = this.query.trim()
    if (!query) return undefined
    const named = this.board.spots.filter(({ title }) => title.toLowerCase().includes(query.toLowerCase())).map((spot) => ({ spot, size: sizeOf(this.board.sizeOf(spot.id)), face: this.board.faceOf(spot.id) }))
    if (!this.answers && !named.length) return undefined
    const { answers } = this
    const shown: Results = { query, named, now, asked: answers ? this.asked.map((spot) => ({ spot, found: answers[spot.id], isWhole: this.whole.has(spot.id) })) : [] }
    const keys = keysOf(shown)
    return { ...shown, chosen: this.picked !== undefined && keys.includes(this.picked) ? this.picked : keys[0] }
  }

  /** Goes `by` results down from the chosen one, or up. */
  step(by: number): void {
    const shown = this.results(0)
    if (!shown?.chosen) return
    const keys = keysOf(shown)
    this.choose(keys[Math.min(Math.max(keys.indexOf(shown.chosen) + by, 0), keys.length - 1)])
  }

  choose(key: string): void {
    this.picked = key
    this.draw()
  }

  /** Whether what shows is what was found for the text as it is now. */
  get isSettled(): boolean {
    return this.query.trim().length < LEAST || this.query === this.answered
  }

  private get asked(): Spot[] {
    return this.board.spots.filter(({ isSearched }) => isSearched)
  }

  /** Searches for `query` once the person stops typing; what is found for the text before it stays until then. */
  type(query: string): void {
    this.query = query
    this.picked = undefined
    this.turn++
    clearTimeout(this.typing)
    if (query.trim().length < LEAST) {
      this.answers = undefined
      this.whole.clear()
    } else this.typing = setTimeout(() => void this.ask(), PAUSE)
    this.draw()
  }

  /** Asks again for the same text, as when an action may have changed what is found. */
  refresh(): void {
    if (this.answers) void this.ask()
  }

  /** Shows every row that the spot `id` found. */
  showAll(id: string): void {
    this.whole.add(id)
    this.draw()
  }

  /** What the spot `id` found, and its item `item`. */
  found(id: string, item: string): { frame: Frame; block: Block } | undefined {
    const frame = this.answers?.[id]?.frame
    const block = frame?.find(item)
    return frame && block && { frame, block }
  }

  private async ask(): Promise<void> {
    const turn = ++this.turn
    const { query } = this
    const answers: Record<string, Drawn> = {}
    const work = this.asked.map(async ({ id }) => {
      answers[id] = await this.remote.drawn(id, SEARCH, { 'openspot.query': query.trim() })
      if (this.answers === answers) this.draw()
    })
    await soon(Promise.all(work), TOGETHER)
    if (turn !== this.turn) return
    this.answers = answers
    this.answered = query
    this.draw()
  }
}
