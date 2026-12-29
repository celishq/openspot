import { SELF } from 'cloudflare:test'
import { addressOf } from '../../src/nostr/address.ts'
import type { NostrEvent } from '../../src/nostr/event.ts'
import { type Message, opened, wrapped } from '../../src/nostr/gift.ts'
import { Key } from '../../src/nostr/key.ts'
import { CLIENT_AUTH, DELETION, GIFT, RECORD, VANISH } from '../../src/nostr/kinds.ts'

const ORIGIN = 'https://api.openspot.sh'
const now = () => Math.floor(Date.now() / 1000)

/** A Mac that holds the key of a channel, connected to its inbox. */
export class Mac {
  readonly frames: unknown[][] = []
  readonly key: Key
  private readonly socket: WebSocket

  private constructor(key: Key, socket: WebSocket) {
    this.key = key
    this.socket = socket
    socket.accept()
    socket.addEventListener('message', ({ data }) => {
      this.frames.push(JSON.parse(data as string))
    })
  }

  /** A Mac at the inbox of `channel`, its own channel when none is given, signed in as `key`. */
  static async connected(key = Key.random(), channel = key.pubkey, ip = crypto.randomUUID()): Promise<Mac> {
    const url = `${ORIGIN}/channels/${addressOf(channel)}`
    const { webSocket } = await SELF.fetch(url, { headers: { upgrade: 'websocket', 'cf-connecting-ip': ip } })
    const mac = new Mac(key, webSocket as WebSocket)
    const [, challenge] = await mac.frame(([kind]) => kind === 'AUTH')
    await mac.publish(CLIENT_AUTH, [['relay', url], ['challenge', challenge as string]], 'AUTH')
    return mac
  }

  /** A Mac with a channel that keeps a message for `keep` seconds, listening to it. */
  static async listening(keep = 600): Promise<Mac> {
    const mac = await Mac.connected()
    await mac.card(keep)
    await mac.listen()
    return mac
  }

  get address(): string {
    return addressOf(this.key.pubkey)
  }

  /** The first frame, now or within ten seconds, that `fits`. */
  async frame(fits: (frame: unknown[]) => boolean): Promise<unknown[]> {
    const end = Date.now() + 10_000
    for (;;) {
      const found = this.frames.find(fits)
      if (found) return found
      if (Date.now() > end) throw new Error(`No such frame came: ${JSON.stringify(this.frames)}`)
      await new Promise((resolve) => setTimeout(resolve, 10))
    }
  }

  /** The relay's answer to `event`. */
  async send(event: NostrEvent, frame = 'EVENT'): Promise<[boolean, string]> {
    this.socket.send(JSON.stringify([frame, event]))
    const [, , taken, words] = await this.frame(([kind, id]) => kind === 'OK' && id === event.id)
    return [taken as boolean, words as string]
  }

  publish(kind: number, tags: string[][], frame?: string): Promise<[boolean, string]> {
    return this.send(this.key.sign({ kind, created_at: now(), tags, content: '' }), frame)
  }

  card = (keep: number) => this.publish(RECORD, [['d', 'openspot.channel'], ['keep', String(keep)]])
  vanish = () => this.publish(VANISH, [['relay', ORIGIN]])
  drop = (gift: NostrEvent) => this.publish(DELETION, [['e', gift.id]])

  async listen(): Promise<unknown[]> {
    this.socket.send(JSON.stringify(['REQ', 'gifts', { kinds: [GIFT], '#p': [this.key.pubkey] }]))
    return this.frame(([kind]) => kind === 'EOSE' || kind === 'CLOSED')
  }

  /** Each gift that came, in order, with the message in it. */
  get messages(): { gift: NostrEvent; message: Message }[] {
    return this.frames.filter(([kind]) => kind === 'EVENT').map(([, , gift]) => ({ gift: gift as NostrEvent, message: opened(gift as NostrEvent, this.key) }))
  }

  /** The gift that holds `content`, once it comes. */
  async message(content: string): Promise<{ gift: NostrEvent; message: Message }> {
    await this.frame(([kind, , gift]) => kind === 'EVENT' && opened(gift as NostrEvent, this.key).content === content)
    return this.messages.find(({ message }) => message.content === content) as { gift: NostrEvent; message: Message }
  }

  /** Answers `to` with `content`, and gives what the relay says of it. */
  answer(to: { gift: NostrEvent; message: Message }, content: string): Promise<[boolean, string]> {
    return this.send(this.answerTo(to, content))
  }

  /** The gift that answers `to` with `content`. */
  answerTo({ gift, message }: { gift: NostrEvent; message: Message }, content: string): NostrEvent {
    return wrapped({ content, tags: [] }, this.key, message.pubkey, { answers: gift.id })
  }

  close(): void {
    this.socket.close()
  }
}
