import type { Person } from '../../src/testing/person.ts'

/** A server folder at work in one runtime, whose jobs and accounts stay when it starts again. */
export type House = {
  /** Starts it, or starts it again, with `toml` over its `server.toml`. */
  start(toml: string): Promise<void>
  /** The status and the text that `who` gets for `lines` sent to `spot`. */
  run(spot: string, who: Person, ...lines: string[]): Promise<[number, string]>
  stop(): Promise<void>
}
