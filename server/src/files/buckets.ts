import type { Spot } from '../spots/spot.ts'
import { BucketAddress } from './bucket-address.ts'
import { Bucket } from './bucket.ts'

/** The buckets that `[files]` of `server.toml` names, each by the variable of `env` that holds its address. */
export class Buckets {
  private readonly variables: Record<string, string>
  private readonly env: Record<string, unknown>

  constructor(variables: Record<string, string> = {}, env: object = {}) {
    this.variables = variables
    this.env = env as Record<string, unknown>
  }

  get names(): string[] {
    return Object.keys(this.variables)
  }

  /** The bucket `name`; throws when its variable holds no address. */
  named(name: string): Bucket {
    const variable = this.variables[name] ?? ''
    const address = this.addressIn(variable)
    if (!address) throw new Error(`The bucket ${name} has no address. Set ${variable} to one such as https://<key>:<secret>@<host>/${name}, with each / and + of the secret as %2F and %2B.`)
    return new Bucket(name, address, this.env[this.wayTo(name)] as { fetch: typeof fetch } | undefined)
  }

  /** The bucket that gets what people send to `spot`, when it binds one. */
  forUploadsTo({ facts: { files = {} } }: Spot): Bucket | undefined {
    const [name] = Object.values(files)
    return name === undefined ? undefined : this.named(name)
  }

  /** The variable that holds a way to the bucket `name` inside a self-hosted server, whose network reaches no private address. */
  wayTo(name: string): string {
    return `${this.variables[name]}_BUCKET`
  }

  /** The origin of each bucket that has an address, which a browser sends files to. */
  get origins(): string[] {
    return [...new Set(Object.values(this.variables).flatMap((variable) => this.addressIn(variable)?.origin ?? []))]
  }

  private addressIn(variable: string): BucketAddress | undefined {
    return BucketAddress.of(this.env[variable] as string | undefined)
  }
}
