import type { NostrEvent } from '../event.ts'
import type { Filter } from '../filter.ts'
import type { Key } from '../key.ts'
import { CLIENT_AUTH } from '../kinds.ts'

/** A websocket to a relay, whose frames are read in the order they come. */
export class Connection {
  private readonly inbox: unknown[][] = []
  private readonly waiting: (() => void)[] = []
  private closed = false
  private subscriptions = 0
  private readonly socket: WebSocket
  private readonly url: string

  private constructor(socket: WebSocket, url: string) {
    this.socket = socket
    this.url = url
    socket.addEventListener('message', (message) => {
      this.inbox.push(JSON.parse(String(message.data)))
      this.wake()
    })
    socket.addEventListener('close', () => {
      this.closed = true
      this.wake()
    })
  }

  /** A connection to the relay at `url`, once its socket opens. */
  static open(url: string): Promise<Connection> {
    return new Promise((resolve, reject) => {
      const socket = new WebSocket(url)
      socket.addEventListener('open', () => resolve(new Connection(socket, url)), { once: true })
      socket.addEventListener('error', () => reject(new Error(`Could not connect to ${url}.`)), { once: true })
    })
  }

  /** A connection over `socket`, already open, to the relay at `url`. */
  static of(socket: WebSocket, url: string): Connection {
    return new Connection(socket, url)
  }

  /** The stored events that match these filters, up to the relay's EOSE. */
  async query(...filters: Filter[]): Promise<NostrEvent[]> {
    const id = `q${this.subscriptions++}`
    this.send(['REQ', id, ...filters])
    const found: NostrEvent[] = []
    for (;;) {
      const frame = await this.next((each) => each[1] === id)
      if (frame[0] === 'EOSE') break
      if (frame[0] === 'CLOSED') throw new Error(`The relay closed ${id}: ${frame[2]}`)
      if (frame[0] === 'EVENT') found.push(frame[2] as NostrEvent)
    }
    this.send(['CLOSE', id])
    return found
  }

  /** Answers the relay's NIP-42 challenge as `key`, or throws when the relay refuses it. */
  async authenticate(key: Key): Promise<void> {
    const [, challenge] = await this.next((frame) => frame[0] === 'AUTH')
    const tags = [['relay', this.url], ['challenge', String(challenge)]]
    const auth = key.sign({ created_at: Math.floor(Date.now() / 1000), kind: CLIENT_AUTH, tags, content: '' })
    this.send(['AUTH', auth])
    const frame = await this.next((each) => each[0] === 'OK' && each[1] === auth.id)
    if (frame[2] !== true) throw new Error(`The relay refused the AUTH of ${key.pubkey}: ${frame[3]}`)
  }

  /** Posts the event and answers the relay's OK: whether it took the event, and its message. */
  async publish(event: NostrEvent): Promise<{ ok: boolean; message: string }> {
    this.send(['EVENT', event])
    const frame = await this.next((each) => each[0] === 'OK' && each[1] === event.id)
    return { ok: frame[2] === true, message: String(frame[3] ?? '') }
  }

  /** Closes the socket. */
  close(): void {
    this.socket.close()
  }

  private send(frame: unknown[]): void {
    this.socket.send(JSON.stringify(frame))
  }

  private async next(match: (frame: unknown[]) => boolean): Promise<unknown[]> {
    for (;;) {
      const index = this.inbox.findIndex(match)
      if (index >= 0) return this.inbox.splice(index, 1)[0]
      if (this.closed) throw new Error('The relay closed the connection.')
      await new Promise<void>((wake) => this.waiting.push(wake))
    }
  }

  private wake(): void {
    for (const each of this.waiting.splice(0)) each()
  }
}
