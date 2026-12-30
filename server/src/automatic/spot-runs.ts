import type { Env } from '../env.ts'
import type { ServerBuild } from '../server-build.ts'
import type { AutomaticRuns } from './automatic-runs.ts'

/** One run of a spot that no person called: the word it heard, when, and how it ended. Times are in milliseconds. */
export type Run = {
  id: string
  word: string
  state: 'running' | 'done' | 'refused' | 'failed'
  started: number
  ended?: number
  /** The line that it ran for, and when that was due. */
  cron?: string
  due?: number
  /** The member who pressed Run Now. */
  by?: string
  error?: string
  /** How often it was started: more than once when the server stopped while it ran. */
  tries: number
}

/** A line of a spot's schedule, and when it is due next. */
export type DueLine = { cron: string; due: number }

/** The automatic runs of `spot` on the server that has `env`. */
export function automaticRunsIn({ RUNS }: Env, spot: string): DurableObjectStub<AutomaticRuns> {
  if (!RUNS) throw new Error('This server has no RUNS. Add the Durable Object to its wrangler.toml.')
  return RUNS.get(RUNS.idFromName(spot))
}

/** Sets the clock of each spot of `served` that has a schedule. */
export async function armAll({ served }: ServerBuild, env: Env): Promise<void> {
  await Promise.all(Object.entries(served).filter(([, { schedule }]) => schedule?.length).map(([id]) => automaticRunsIn(env, id).arm(id)))
}
