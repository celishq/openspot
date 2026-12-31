import { type Asked, BucketAddress } from './bucket-address.ts'

/** A file of a bucket, as a list gives it: its path, its bytes and when it last changed. */
export type Kept = { path: string; size: number; changed: string }

const ENTITIES: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" }

const plain = (xml: string) => xml.replace(/&(?:#x([0-9a-f]+)|#(\d+)|(\w+));/gi, (all, hex, decimal, name) => (name ? ENTITIES[name] ?? all : String.fromCodePoint(hex ? Number.parseInt(hex, 16) : Number(decimal))))

/** What the first `tag` of `xml` holds. */
const textIn = (xml: string, tag: string) => plain(new RegExp(`<${tag}>([^<]*)</${tag}>`).exec(xml)?.[1] ?? '')

/** The variable that holds a way to the bucket of `variable` inside a self-hosted server, whose network reaches no private address. */
export const wayTo = (variable: string) => `${variable}_BUCKET`

/** A bucket of a server, which speaks S3, such as one of R2. */
export class Bucket {
  readonly address: BucketAddress
  private readonly name: string
  private readonly way: { fetch: typeof fetch }

  constructor(name: string, address: BucketAddress, way: { fetch: typeof fetch } = { fetch: (...asked) => fetch(...asked) }) {
    this.name = name
    this.address = address
    this.way = way
  }

  /** The bucket `name`, whose address `variable` of `env` holds; throws when it holds none. */
  static in(env: object, name: string, variable: string): Bucket {
    const given = env as Record<string, unknown>
    const address = BucketAddress.of(given[variable] as string | undefined)
    if (!address) throw new Error(`The bucket ${name} has no address. Set ${variable} to one such as https://<key>:<secret>@<host>/${name}, with each / and + of the secret as %2F and %2B.`)
    return new Bucket(name, address, given[wayTo(variable)] as { fetch: typeof fetch } | undefined)
  }

  /** The bytes and the type of the file `path`, when there is one. */
  async facts(path: string): Promise<{ size: number; type: string } | undefined> {
    const { status, headers } = await this.send('HEAD', path, {}, undefined, [404])
    return status === 404 ? undefined : { size: Number(headers.get('content-length')), type: headers.get('content-type') ?? '' }
  }

  /** Writes `text` of `type` as the file `path`. */
  async write(path: string, text: string, type: string): Promise<void> {
    await this.send('PUT', path, { headers: { 'content-type': type } }, text)
  }

  /** Copies the file `from` to `path`, and gives whether there was one. */
  async copy(from: string, path: string): Promise<boolean> {
    const answer = await this.send('PUT', path, { headers: { 'x-amz-copy-source': this.address.sourceOf(from) } }, undefined, [404])
    const said = await answer.text()
    if (answer.ok && said.includes('<Error>')) throw this.fault(said, answer.status)
    return answer.ok
  }

  /** The answer that holds the file `path`; throws when there is none. */
  read(path: string): Promise<Response> {
    return this.send('GET', path)
  }

  /** Up to 1,000 files whose path starts with `folder`, by their paths, from the first after `after`. */
  async list(folder: string, after = ''): Promise<Kept[]> {
    const said = await (await this.send('GET', '', { query: { 'list-type': '2', prefix: folder, ...(after ? { 'start-after': after } : {}) } })).text()
    return [...said.matchAll(/<Contents>([\s\S]*?)<\/Contents>/g)].map(([, one]) => ({ path: textIn(one, 'Key'), size: Number(textIn(one, 'Size')), changed: textIn(one, 'LastModified') }))
  }

  async delete(path: string): Promise<void> {
    await this.send('DELETE', path)
  }

  /** What the bucket answers; throws with its own words when it refuses with a status that `fine` doesn't have. */
  async send(method: string, path: string, asked: Asked = {}, body?: string, fine: number[] = []): Promise<Response> {
    let answer: Response
    try {
      answer = await this.way.fetch(this.address.link(method, path, asked), { method, headers: asked.headers, body })
    } catch (error) {
      throw new Error(`The bucket ${this.name} didn't answer: ${error instanceof Error ? error.message : String(error)}`)
    }
    if (answer.ok || fine.includes(answer.status)) return answer
    throw this.fault(await answer.text(), answer.status)
  }

  private fault(said: string, status: number): Error {
    return new Error(`The bucket ${this.name} refused: ${textIn(said, 'Message') || `it answered ${status}.`}`)
  }
}
