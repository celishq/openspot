import type { Person } from '../../src/testing/person.ts'

/** A server folder at work in one runtime, whose jobs and accounts stay when it starts again. */
export type House = {
  /** Starts it, or starts it again, with `toml` over its `server.toml`, as if it was `away` for so many milliseconds. */
  start(toml: string, away?: number): Promise<void>
  /** How many lines of schedules it keeps. */
  lines(): number
  /** The status and the text that `who` gets for `lines` sent to `spot`. */
  run(spot: string, who: Person, ...lines: string[]): Promise<[number, string]>
  /** What anyone gets for a call of `path`. */
  call(path: string, given?: { method?: string; headers?: Record<string, string>; body?: string }): Promise<{ status: number; headers: Headers; text: () => Promise<string> }>
  stop(): Promise<void>
}
