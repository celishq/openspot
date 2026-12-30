import { Access } from './access/access.ts'
import { type Config, textOf } from './config.ts'
import type { DatabaseEngine } from './databases/sql.ts'
import type { Env } from './env.ts'
import { Log } from './log.ts'
import { type Served, Spot } from './spots/spot.ts'

/** A server of spots at work: its spots, who may run them, the Worker's env, and its log. */
export class SpotServer {
  readonly config: Config
  readonly access: Access
  readonly spots: Record<string, Spot>
  readonly env: Env
  readonly log: Log
  /** What asks its databases, when it has some. */
  readonly engine?: DatabaseEngine

  constructor(config: Config, served: Record<string, Served>, env: Env, wait: (work: Promise<unknown>) => void, engine?: DatabaseEngine) {
    this.config = config
    this.access = new Access(config)
    this.spots = Object.fromEntries(Object.entries(served).map(([id, one]) => [id, new Spot(id, one)]))
    this.env = env
    this.engine = engine
    this.log = new Log((config.log && textOf(config.log, env)) ?? 'stdout', wait)
  }

  /** The origin that people reach it at, as `url` of its config says, or else that of `request`. */
  originOf(request: Request): string {
    return new URL((this.config.url && textOf(this.config.url, this.env)) ?? request.url).origin
  }
}
