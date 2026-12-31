import { hmac } from '@noble/hashes/hmac.js'
import { sha256 } from '@noble/hashes/sha2.js'
import { bytesToHex, utf8ToBytes } from '@noble/hashes/utils.js'

/** What a link asks for beside its path: a query, headers that its request must have as they are, and how many seconds it works. */
export type Asked = { query?: Record<string, string>; headers?: Record<string, string>; seconds?: number }

/** The region that a bucket has when its address names none; R2 takes it too. */
const REGION = 'us-east-1'

const signed = (key: Uint8Array, text: string) => hmac(sha256, key, utf8ToBytes(text))
const encoded = (text: string) => encodeURIComponent(text).replace(/[!'()*]/g, (each) => `%${each.charCodeAt(0).toString(16).toUpperCase()}`)

/** The path of a bucket, or of a file in it, as an address has it. */
const encodedPath = (path: string) => path.split('/').map(encoded).join('/')

/** The address of an S3 bucket with its keys, such as `https://<key>:<secret>@<host>/receipts?region=eu-central-1`. */
export class BucketAddress {
  private readonly url: URL

  private constructor(url: URL) {
    this.url = url
  }

  /** The address that `text` holds, when it is one of a bucket. */
  static of(text = ''): BucketAddress | undefined {
    const url = URL.canParse(text) ? new URL(text) : undefined
    return url && /^https?:$/.test(url.protocol) && url.username && url.password && /^\/[^/]+$/.test(url.pathname) ? new BucketAddress(url) : undefined
  }

  /** The origin that a browser sends a file to. */
  get origin(): string {
    return this.url.origin
  }

  /** The host with its port. */
  get host(): string {
    return `${this.url.hostname}:${this.url.port || (this.isEncrypted ? 443 : 80)}`
  }

  get isEncrypted(): boolean {
    return this.url.protocol === 'https:'
  }

  /** Where the file `path` of the bucket is, for a copy of it. */
  sourceOf(path: string): string {
    return `${this.url.pathname}/${encodedPath(path)}`
  }

  /** A link that anyone who has it can use to do `method` with the file `path`, or with the bucket for none, until its seconds are over. */
  link(method: string, path: string, { query = {}, headers = {}, seconds = 60 }: Asked = {}, now = new Date()): string {
    const time = now.toISOString().replace(/[-:]|\.\d+/g, '')
    const scope = `${time.slice(0, 8)}/${this.url.searchParams.get('region') ?? REGION}/s3/aws4_request`
    const named = Object.entries({ ...headers, host: this.url.host }).map(([name, value]) => [name.toLowerCase(), value.trim()]).sort(([one], [other]) => (one < other ? -1 : 1))
    const names = named.map(([name]) => name).join(';')
    const asked = Object.entries({
      ...query, 'X-Amz-Algorithm': 'AWS4-HMAC-SHA256', 'X-Amz-Credential': `${decodeURIComponent(this.url.username)}/${scope}`, 'X-Amz-Date': time, 'X-Amz-Expires': String(seconds), 'X-Amz-SignedHeaders': names,
    }).map(([name, value]) => `${encoded(name)}=${encoded(value)}`).sort().join('&')
    const place = path ? this.sourceOf(path) : this.url.pathname
    const request = [method, place, asked, ...named.map(([name, value]) => `${name}:${value}`), '', names, 'UNSIGNED-PAYLOAD'].join('\n')
    const key = scope.split('/').reduce(signed, utf8ToBytes(`AWS4${decodeURIComponent(this.url.password)}`))
    const signature = bytesToHex(signed(key, ['AWS4-HMAC-SHA256', time, scope, bytesToHex(sha256(utf8ToBytes(request)))].join('\n')))
    return `${this.origin}${place}?${asked}&X-Amz-Signature=${signature}`
  }
}
