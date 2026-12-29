import { Latest } from '../latest.ts'
import type { Drawn, RemoteSpots } from '../remote-spots.ts'

/** How old the cards are when they're asked for again, in milliseconds. */
const STALE = 30_000

/** What each spot shows on its card, as it last said. */
export class LiveCards {
  faces: Record<string, Drawn> = {}
  private asks: Record<string, Latest> = {}
  private askedAt = 0
  private readonly remote: RemoteSpots
  private readonly draw: () => void

  constructor(remote: RemoteSpots, draw: () => void) {
    this.remote = remote
    this.draw = draw
  }

  /** Forgets what every card shows, and asks the spots `ids`. */
  start(ids: string[]): void {
    this.faces = {}
    this.asks = {}
    this.askedAt = 0
    this.refresh(ids)
  }

  /** Asks the spots `ids` again when the cards are old. */
  refresh(ids: string[]): void {
    if (Date.now() - this.askedAt < STALE) return
    this.askedAt = Date.now()
    for (const id of ids) void this.ask(id)
  }

  /** Asks the spot `id` for its card, which keeps what it says until the answer. */
  async ask(id: string): Promise<void> {
    const { asks } = this
    asks[id] ??= new Latest()
    const isNewest = asks[id].next()
    const face = await this.remote.drawn(id, 'show', { 'openspot.event': 'openspot.panel.open' })
    if (this.asks !== asks || !isNewest()) return
    const was = this.faces[id]
    if (was && was.error === face.error && (face.frame ? face.frame.equals(was.frame) : !was.frame)) return
    this.faces[id] = face
    this.draw()
  }

  /** What the card of the spot `id` shows. */
  of(id: string): Drawn {
    return this.faces[id] ?? {}
  }

  get countsDown(): boolean {
    return Object.values(this.faces).some(({ frame }) => frame?.countsDown)
  }
}
