import { Refusal } from '../refusal.ts'
import type { Bucket } from './bucket.ts'

/** A file that a person sent with an action: its name, its bytes and its type, and the id that `keep` finds it by. */
export type SentFile = { name: string; size: number; type: string; upload: string }

/** Where a bucket holds what people sent until a spot keeps it. It sorts after the folders of a spot, and a rule of the bucket empties it each day. */
export const UPLOADS = '~uploads/'

const TEXT = /^upload:([0-9a-f-]{36})\/([^/]+)$/
const NAME_LIMIT = 200

/** A name that is safe as the last part of a path: with no folder and nothing that isn't seen. */
const nameOf = (text: string) => (text.split(/[\\/]/).pop() ?? '').replace(/\p{Cc}/gu, '').replace(/^\.+/, '').slice(-NAME_LIMIT) || 'file'

/** A file that a person sends to the bucket of a spot before they run its action, which gets it as the text `upload:<id>/<name>`. */
export class Upload {
  readonly id: string
  readonly name: string

  constructor(name: string, id: string = crypto.randomUUID()) {
    this.id = id
    this.name = nameOf(name)
  }

  /** The upload that `text` names, when it names one. */
  static of(text: unknown): Upload | undefined {
    const [, id, name] = (typeof text === 'string' && TEXT.exec(text)) || []
    try {
      return id === undefined ? undefined : new Upload(decodeURIComponent(name), id)
    } catch {
      return undefined
    }
  }

  get text(): string {
    return `upload:${this.id}/${encodeURIComponent(this.name)}`
  }

  /** Where `bucket` holds the upload `id` of `spot`. */
  static path(spot: string, id: string): string {
    return `${UPLOADS}${spot}/${id}`
  }

  /** The file as `bucket` holds it for `spot`; throws a refusal when it isn't there, or not any more. */
  async sent(bucket: Bucket, spot: string): Promise<SentFile> {
    const found = await bucket.facts(Upload.path(spot, this.id))
    if (!found) throw new Refusal(`${this.name} isn't there any more. Add it again.`, 400)
    return { name: this.name, ...found, upload: this.id }
  }
}
