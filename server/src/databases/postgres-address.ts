import type { DatabaseAddress } from './sql.ts'

const OFF = ['0', 'false']

/** The address of a Postgres, such as `postgres://user:password@host:5432/shop`, and whether it asks for encryption. */
export class PostgresAddress {
  private readonly url: URL

  private constructor(url: URL) {
    this.url = url
  }

  /** The address that `text` holds, when it is one of a Postgres. */
  static of(text = ''): PostgresAddress | undefined {
    const url = URL.canParse(text) ? new URL(text) : undefined
    return url?.hostname && /^postgres(ql)?:$/.test(url.protocol) ? new PostgresAddress(url) : undefined
  }

  /** The host with its port. */
  get host(): string {
    return `${this.url.hostname}:${this.url.port || 5432}`
  }

  get user(): string {
    return decodeURIComponent(this.url.username)
  }

  get password(): string {
    return decodeURIComponent(this.url.password)
  }

  get database(): string {
    return decodeURIComponent(this.url.pathname.slice(1))
  }

  /** Whether `sslmode` asks for encryption, or without one, any other option of it, such as `ssl=true`. */
  get isEncrypted(): boolean {
    const mode = this.url.searchParams.get('sslmode')
    return mode === null ? this.encryption.some(([, value]) => !OFF.includes(value)) : mode !== 'disable'
  }

  /** The address with one option of encryption: none, or one that checks the certificate. */
  get text(): string {
    const url = new URL(this.url)
    for (const [name] of this.encryption) url.searchParams.delete(name)
    url.searchParams.set('sslmode', this.isEncrypted ? 'verify-full' : 'disable')
    return url.href
  }

  private get encryption(): [string, string][] {
    return [...this.url.searchParams].filter(([name]) => name.startsWith('ssl'))
  }
}

/** What `pg` takes to connect to `address`. It gets each part of a Hyperdrive alone, since `workerd` leaves a password such as `p@ss` as it is in its `connectionString`, which is then no URL. */
export function connectionTo(address: DatabaseAddress): Partial<Record<'connectionString' | 'host' | 'user' | 'password' | 'database', string>> & { port?: number } {
  if (typeof address === 'string') return { connectionString: PostgresAddress.of(address)?.text ?? address }
  const { host, port, user, password, database } = address
  return { host, port, user, password, database }
}
