import type { Config } from './config.ts'
import type { DatabaseEngine } from './databases/sql.ts'
import type { Served } from './spots/spot.ts'

/** What the build makes of a server's folder: what its `server.toml` says, its spots by their ids, and what asks its databases, when it has some. */
export type ServerBuild = { config: Config; served: Record<string, Served>; engine?: DatabaseEngine }
