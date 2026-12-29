import type { Block } from '../../frame/blocks.ts'
import { Frame } from '../../frame/frame.ts'
import type { Spot } from '../board/spot.ts'
import type { RemoteSpots } from '../remote-spots.ts'
import type { Found, Results } from '../search/results.ts'
import { soon } from './soon.ts'

/** How long a person stops typing before the spots are asked, and how long the first of them may take to show together, in milliseconds. */
const PAUSE = 150
const TOGETHER = 150

/** The fewest letters that the spots are asked for. */
const LEAST = 2

/** The search of the board: what a person typed, and what each spot finds for it. */
export class LiveSearch {
  query = ''
  private answers?: Record<string, Found>
  /** The text that `answers` are for. */
  private answered = ''
  private readonly whole = new Set<string>()
  /** Counts the texts, so an answer to an older one never shows. */
  private turn = 0
  private typing?: ReturnType<typeof setTimeout>
  private readonly remote: RemoteSpots
  private readonly spots: () => Spot[]
  private readonly draw: () => void

  constructor(remote: RemoteSpots, spots: () => Spot[], draw: () => void) {
    this.remote = remote
    this.spots = spots
    this.draw = draw
  }

  /** What shows in place of the board, or nothing until there is something to show. */
  get results(): Results | undefined {
    const query = this.query.trim()
    if (!query) return undefined
    const named = this.spots().filter(({ title }) => title.toLowerCase().includes(query.toLowerCase()))
    if (!this.answers) return named.length ? { query, named, asked: [] } : undefined
    return { query, named, asked: this.asked.map((spot) => ({ spot, found: this.answers?.[spot.id], isWhole: this.whole.has(spot.id) })) }
  }

  /** Whether what shows is what was found for the text as it is now. */
  get isSettled(): boolean {
    return this.query.trim().length < LEAST || this.query === this.answered
  }

  private get asked(): Spot[] {
    return this.spots().filter(({ isSearched }) => isSearched)
  }

  /** Searches for `query` once the person stops typing; what is found for the text before it stays until then. */
  type(query: string): void {
    this.query = query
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
    const answers: Record<string, Found> = {}
    const work = this.asked.map(async ({ id }) => {
      const answer = await this.remote.call(id, 'search', { 'openspot.query': query.trim() })
      answers[id] = answer.kind === 'error' ? { error: answer.text } : { frame: answer.kind === 'nothing' ? undefined : new Frame(answer.text) }
      if (this.answers === answers) this.draw()
    })
    await soon(Promise.all(work), TOGETHER)
    if (turn !== this.turn) return
    this.answers = answers
    this.answered = query
    this.draw()
  }
}
