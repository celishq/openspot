import { linesOf } from '../frame/lines.ts'
import { authorization } from '../nostr/http.ts'
import { type Answer, answerOf } from '../frame/answer.ts'
import type { Session } from './session.ts'

/** The inputs of a call, by name; a list gives each of its values. */
export type Inputs = Record<string, string | string[]>

/** The body that calls `word` with `inputs`. */
export const bodyOf = (word: string, inputs: Inputs) =>
  linesOf([{ key: 'arg', value: word }, ...Object.entries(inputs).flatMap(([name, given]) => [given].flat().map((value) => ({ key: `input.${name}`, value })))])

/** The spots of the server that a page came from, called as the person of `session`, or as anyone when there is none. */
export class RemoteSpots {
  session?: Session
  private readonly origin: string

  constructor(origin: string) {
    this.origin = origin
  }

  /** The spots that the person may run, as the lines of a frame. */
  list(): Promise<string> {
    return this.ask('GET', '/spots')
  }

  /** The `spot.toml` of the spot `id`. */
  toml(id: string): Promise<string> {
    return this.ask('GET', `/spots/${encodeURIComponent(id)}/spot.toml`)
  }

  /** What `word` of the spot `id` answers to `inputs`. */
  async call(id: string, word: string, inputs: Inputs): Promise<Answer> {
    try {
      return answerOf(await this.ask('POST', `/spots/${encodeURIComponent(id)}`, bodyOf(word, inputs)))
    } catch (error) {
      return { kind: 'error', text: error instanceof Error ? error.message : String(error) }
    }
  }

  private async ask(method: string, path: string, body?: string): Promise<string> {
    const url = `${this.origin}${path}`
    const headers: Record<string, string> = this.session ? { authorization: authorization(this.session.key, url, method, body ?? null) } : {}
    const answer = await fetch(url, { method, body, headers }).catch(() => {
      throw new Error("The server didn't answer. Check your connection, then try again.")
    })
    const text = await answer.text()
    if (answer.ok) return text
    let why: unknown
    try {
      why = JSON.parse(text).error
    } catch {}
    throw new Error(typeof why === 'string' ? why : `The server answered ${answer.status}.`)
  }
}
