import { Access } from './access/access.ts'
import { type Config, textOf } from './config.ts'
import type { DatabaseEngine } from './databases/sql.ts'
import type { Env } from './env.ts'
import { Buckets } from './files/buckets.ts'
import { Log } from './log.ts'
import type { ServerBuild } from './server-build.ts'
import { Spot } from './spots/spot.ts'
import { TimeZone } from './time-zone.ts'

/** A server of spots at work: its spots, who may run them, the Worker's env, its buckets, and its log. */
export class SpotServer {
  readonly config: Config
  readonly access: Access
  readonly spots: Record<string, Spot>
  readonly env: Env
  /** The buckets that its spots keep files in. */
  readonly buckets: Buckets
  readonly log: Log
  /** What asks its databases, when it has some. */
  readonly engine?: DatabaseEngine

  constructor({ config, served, engine }: ServerBuild, env: Env, wait: (work: Promise<unknown>) => void) {
    this.config = config
    this.access = new Access(config)
    this.spots = Object.fromEntries(Object.entries(served).map(([id, one]) => [id, new Spot(id, one)]))
    this.env = env
    this.buckets = new Buckets(config.files, env)
    this.engine = engine
    this.log = new Log((config.log && textOf(config.log, env)) ?? 'stdout', wait)
  }

  /** The time zone of its schedules and of the times that it shows. */
  get zone(): TimeZone {
    return new TimeZone(this.config.timezone)
  }

  /** The origin that people reach it at, as `url` of its config says, or else that of `request`. */
  originOf(request: Request): string {
    return new URL((this.config.url && textOf(this.config.url, this.env)) ?? request.url).origin
  }
}
