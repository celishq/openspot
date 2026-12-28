import { DurableObject } from 'cloudflare:workers'
import { isEvent, type NostrEvent } from '../event.ts'
import { type Filter, isFilter, matches } from '../filter.ts'
import { authRefusal, opened, type Session } from './session.ts'

/** What a relay says to one socket. */
export type Frame = ['AUTH', string] | ['NOTICE', string] | ['OK', string, boolean, string] | ['CLOSED', string, string] | ['EVENT', string, NostrEvent] | ['EOSE', string]

const FULL = 'error: the subscriptions of this socket are too large; close one, or ask for less'

const seconds = () => Math.floor(Date.now() / 1000)

/** A relay in one Durable Object: NIP-01 over hibernating websockets and NIP-42. What it takes, keeps and shows is its subclass's. */
export abstract class RelayObject<Env> extends DurableObject<Env> {
  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env)
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'))
  }

  /** Stores and delivers `event`, which has an event's shape, unless the relay refuses it; answers the last two parts of its OK frame. */
  protected abstract admit(event: NostrEvent, session: Session): [boolean, string] | Promise<[boolean, string]>

  /** The kept events that pass one of `filters` and that `session` may see. */
  protected abstract found(filters: Filter[], session: Session): NostrEvent[]

  /** Whether `session` may see `event`. */
  protected abstract shows(event: NostrEvent, session: Session): boolean

  /** Takes one fact of usage: its name, texts and numbers. */
  protected usage(_event: string, _blobs: (string | null)[], _doubles: number[] = []): void {}

  /** Accepts a websocket upgrade and sends its NIP-42 challenge. */
  async fetch(request: Request): Promise<Response> {
    if (request.headers.get('upgrade')?.toLowerCase() !== 'websocket') {
      return new Response('Openspot relay: connect with a websocket.', { status: 426 })
    }
    const pair = new WebSocketPair()
    this.ctx.acceptWebSocket(pair[1])
    const session = opened(request)
    pair[1].serializeAttachment(session)
    this.send(pair[1], ['AUTH', session.challenge])
    this.usage('relay.connection.opened', [(request.cf?.country as string | undefined) ?? null], [this.ctx.getWebSockets().length])
    return new Response(null, { status: 101, webSocket: pair[0] })
  }

  /** One client frame: EVENT, REQ, CLOSE or AUTH. */
  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    const frame = parsed(message)
    let result: string | null = null
    if (!frame) this.send(ws, ['NOTICE', 'invalid: malformed frame'])
    else if (frame[0] === 'EVENT') result = await this.publish(ws, frame[1])
    else if (frame[0] === 'REQ') this.subscribe(ws, frame)
    else if (frame[0] === 'CLOSE') this.unsubscribe(ws, frame[1])
    else if (frame[0] === 'AUTH') this.authenticate(ws, frame[1])
    else this.send(ws, ['NOTICE', `invalid: unknown frame ${frame[0]}`])
    this.usage('relay.message', [null, (frame?.[0] as string | undefined) ?? null, result])
  }

  webSocketClose(ws: WebSocket, code: number, reason: string): void {
    this.end(ws)
    ws.close(code === 1005 || code === 1006 ? 1000 : code, reason)
  }

  webSocketError(ws: WebSocket): void {
    this.end(ws)
    ws.close(1011, 'the socket errored')
  }

  /** Logs how long the socket was open. */
  private end(ws: WebSocket): void {
    const { opened_at } = this.session(ws)
    this.usage('relay.connection.closed', [null], opened_at === undefined ? [] : [seconds() - opened_at])
  }

  /** Answers the event's OK frame and returns its result: `ok`, a duplicate or the refusal. */
  private async publish(ws: WebSocket, payload: unknown): Promise<string> {
    const id = (payload as { id?: unknown })?.id
    const [taken, words] = isEvent(payload) ? await this.admit(payload, this.session(ws)) : ([false, 'invalid: malformed event'] as const)
    this.send(ws, ['OK', typeof id === 'string' ? id : '', taken, words])
    return words || 'ok'
  }

  private subscribe(ws: WebSocket, frame: unknown[]): void {
    const id = frame[1]
    if (typeof id !== 'string' || !id.length) {
      this.send(ws, ['NOTICE', 'invalid: malformed subscription id'])
      return
    }
    const filters = frame.slice(2)
    if (!filters.length || !filters.every(isFilter)) {
      this.send(ws, ['CLOSED', id, 'invalid: malformed filters'])
      return
    }
    const session = this.session(ws)
    const refused = this.refusalOfReader(session)
    if (refused) {
      this.send(ws, ['CLOSED', id, refused])
      return
    }
    session.subscriptions.set(id, filters)
    if (!this.hold(ws, session)) {
      session.subscriptions.delete(id)
      this.hold(ws, session)
      this.send(ws, ['CLOSED', id, FULL])
      return
    }
    for (const event of this.found(filters, session)) this.send(ws, ['EVENT', id, event])
    this.send(ws, ['EOSE', id])
  }

  /** Why `session` may not subscribe, or null when it may. */
  protected refusalOfReader(_session: Session): string | null {
    return null
  }

  private unsubscribe(ws: WebSocket, id: unknown): void {
    if (typeof id !== 'string') {
      this.send(ws, ['NOTICE', 'invalid: malformed subscription id'])
      return
    }
    const session = this.session(ws)
    session.subscriptions.delete(id)
    this.hold(ws, session)
    this.send(ws, ['CLOSED', id, ''])
  }

  private authenticate(ws: WebSocket, payload: unknown): void {
    if (!isEvent(payload)) {
      this.send(ws, ['OK', '', false, 'invalid: malformed auth event'])
      return
    }
    const session = this.session(ws)
    const refused = authRefusal(payload, session, seconds())
    if (refused) {
      this.send(ws, ['OK', payload.id, false, refused])
      return
    }
    const isKept = this.hold(ws, { ...session, pubkey: payload.pubkey })
    this.send(ws, ['OK', payload.id, isKept, isKept ? '' : FULL])
  }

  /** Sends `event` to each socket that subscribed to it and may see it. */
  protected deliver(event: NostrEvent): void {
    for (const ws of this.ctx.getWebSockets()) {
      const session = this.session(ws)
      const matched = [...session.subscriptions].filter(([, filters]) => filters.some((filter) => matches(event, filter)))
      if (!matched.length || !this.shows(event, session)) continue
      for (const [id] of matched) this.send(ws, ['EVENT', id, event])
    }
  }

  private session(ws: WebSocket): Session {
    return (ws.deserializeAttachment() as Session | null) ?? { url: '', challenge: '', pubkey: null, subscriptions: new Map() }
  }

  /** Keeps `session` with its socket, through hibernation too, or keeps the one before and answers false when it is over the 16,384 bytes that a socket holds. */
  private hold(ws: WebSocket, session: Session): boolean {
    try {
      ws.serializeAttachment(session)
      return true
    } catch {
      return false
    }
  }

  private send(ws: WebSocket, frame: Frame): void {
    ws.send(JSON.stringify(frame))
  }
}

function parsed(message: string | ArrayBuffer): unknown[] | null {
  if (typeof message !== 'string') return null
  try {
    const value: unknown = JSON.parse(message)
    return Array.isArray(value) && typeof value[0] === 'string' ? value : null
  } catch {
    return null
  }
}
