import { MEMBER } from '../access/member-header.ts'
import { type Answer, answerOf } from '../frame/answer.ts'
import { Frame } from '../frame/frame.ts'
import { linesOf } from '../frame/lines.ts'
import { readFrame } from '../frame/tree.ts'
import { authorization } from '../nostr/http.ts'
import { SpotToml } from '../spots/spot-toml.ts'
import { messageOf } from './message.ts'
import { type RemoteSpot, spotOf } from './remote-spot.ts'
import type { OwnSpot } from './own/own-spot.ts'
import type { Session } from './sign-in/session.ts'

/** The inputs of a call, by name; a list gives each of its values. */
export type Inputs = Record<string, string | string[]>

/** What takes one file: where it goes, the headers that go with it, and the text that an action takes for it. */
export type FileLink = { url: string; headers: Record<string, string>; file: string }

/** What a spot answered to be drawn: its frame, if it printed one, or why it failed. */
export type Drawn = { frame?: Frame; error?: string }

/** The body that calls `word` with `inputs`. */
export const bodyOf = (word: string, inputs: Inputs) =>
  linesOf([{ key: 'arg', value: word }, ...Object.entries(inputs).flatMap(([name, given]) => [given].flat().map((value) => ({ key: `input.${name}`, value })))])

/** The text of `answer`, whose frames `soon` gets as each one ends before the last. */
async function frames(answer: Response, soon: (text: string) => void): Promise<string> {
  const reader = answer.body?.pipeThrough(new TextDecoderStream()).getReader()
  let text = ''
  let sent = -1
  for (let read = await reader?.read(); read && !read.done; read = await reader?.read()) {
    text += read.value
    const end = text.lastIndexOf('\n---\n')
    if (end > sent) soon(text.slice(0, end))
    sent = end
  }
  return text
}

/** The spots of the server that a page came from, called as the person of `session`, or as anyone when there is none, and those that the page runs itself. */
export class RemoteSpots {
  session?: Session
  /** The name that the server last knew the person by, if they are a member. */
  member?: string
  /** What each spot last said of itself. */
  readonly tomls = new Map<string, SpotToml>()
  /** The spots that the page runs itself. */
  readonly own: OwnSpot[]
  private readonly origin: string

  constructor(origin: string, own: OwnSpot[] = []) {
    this.origin = origin
    this.own = own
  }

  /** The name under which the browser keeps what the person made of the page. */
  get person(): string {
    return this.session?.key.pubkey ?? 'anyone'
  }

  private ownOf(id: string): OwnSpot | undefined {
    return this.own.find(({ spot }) => spot.id === id)
  }

  /** Opens the spot `id` of the page, when it has no sheet to show now; whether it did. */
  press(id: string): boolean {
    return this.ownOf(id)?.press() === true
  }

  /** Asks for the passkey again before an action of the spot `id`, when it was last used long ago; the page runs its own with no key. */
  async confirm(id: string): Promise<void> {
    if (!this.ownOf(id)) await this.session?.confirm()
  }

  /** The spots of the server that the person may run. */
  async list(): Promise<RemoteSpot[]> {
    const answer = await this.send('GET', '/spots')
    const name = answer.headers.get(MEMBER)
    this.member = name === null ? undefined : decodeURIComponent(name)
    return readFrame(await answer.text()).rows.map(({ block }) => spotOf(block))
  }

  /** Calls as the person of `session` from now on, and forgets what the spots said to the one before. */
  signIn(session: Session): void {
    this.session = session
    this.tomls.clear()
  }

  /** What the spot `id` says of itself now. */
  async toml(id: string): Promise<SpotToml> {
    const toml = new SpotToml(this.ownOf(id)?.toml ?? await this.ask('GET', `/spots/${encodeURIComponent(id)}/spot.toml`))
    this.tomls.set(id, toml)
    return toml
  }

  /** What `word` of the spot `id` draws for `inputs`. */
  async drawn(id: string, word: string, inputs: Inputs): Promise<Drawn> {
    const { kind, text } = await this.call(id, word, inputs)
    return kind === 'error' ? { error: text } : { frame: kind === 'nothing' ? undefined : new Frame(text) }
  }

  /** What `word` of the spot `id` answers to `inputs`. `soon` gets each answer that a later one replaces. */
  async call(id: string, word: string, inputs: Inputs, soon?: (answer: Answer) => void): Promise<Answer> {
    try {
      const own = this.ownOf(id)
      if (own) return answerOf(await own.answer(word))
      const answer = await this.send('POST', `/spots/${encodeURIComponent(id)}`, bodyOf(word, inputs))
      return answerOf(await (soon ? frames(answer, (text) => soon(answerOf(text))) : answer.text()))
    } catch (error) {
      return { kind: 'error', text: messageOf(error) }
    }
  }

  /** Where `file` goes to be the input `field` of the action `word` of the spot `id`. */
  async link(id: string, word: string, field: string, file: File): Promise<FileLink> {
    const lines = Object.entries({ arg: word, input: field, name: file.name, size: String(file.size), type: file.type })
    return JSON.parse(await this.ask('POST', `/spots/${encodeURIComponent(id)}/files`, linesOf(lines.map(([key, value]) => ({ key, value })))))
  }

  private async ask(method: string, path: string, body?: string): Promise<string> {
    return (await this.send(method, path, body)).text()
  }

  /** What the server answers, unless it refuses. */
  private async send(method: string, path: string, body?: string): Promise<Response> {
    const url = `${this.origin}${path}`
    const headers: Record<string, string> = this.session ? { authorization: authorization(this.session.key, url, method, body ?? null) } : {}
    const answer = await fetch(url, { method, body, headers }).catch(() => {
      throw new Error("The server didn't answer. Check your connection, then try again.")
    })
    if (answer.ok) return answer
    let why: unknown
    try {
      why = ((await answer.json()) as { error?: unknown }).error
    } catch {}
    throw new Error(typeof why === 'string' ? why : `The server answered ${answer.status}.`)
  }
}
