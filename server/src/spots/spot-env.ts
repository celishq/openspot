import type { Caller } from '../access/access.ts'
import { SpotRuns } from '../automatic/spot-runs.ts'
import type { Reach } from '../access/reach.ts'
import { type Sql, sqlOf } from '../databases/sql.ts'
import { Bucket } from '../files/bucket.ts'
import { type Files, filesOf } from '../files/spot-files.ts'
import type { Field } from '../frame/lines.ts'
import { SpotJobs } from '../jobs/spot-jobs.ts'
import type { Call } from './call.ts'
import { CallSettings } from './settings.ts'
import type { Spot } from './spot.ts'

type Given = {
  call: { id: string }
  caller: Caller
  limit: () => Promise<boolean>
  settings: Record<string, unknown>
  setting: { get: (name: string) => Promise<unknown> }
  sql?: Record<string, Sql>
  files?: Record<string, Files>
  runs?: { recent: () => Promise<Record<string, unknown>[]> }
  job?: {
    start: (name: string, input: Record<string, unknown>, more?: { title?: string; once?: string }) => Promise<Record<string, unknown>[]>
    waiting: () => Promise<Record<string, unknown>[]>
  }
}

/** The names of `SpotEnv` that no binding takes. */
export const RESERVED: Record<keyof Given, true> = { call: true, caller: true, limit: true, settings: true, setting: true, sql: true, files: true, runs: true, job: true }

/**
 * The env that a spot's call gets: `call.id`, the same each time a part of a job runs again, `caller`, who made it, `limit`, which answers false past 5 calls a minute to the spot from the
 * caller's IP, and true for a call with none, `settings`, each of its settings by name less the secrets, `setting.get`, which gives one, a secret too, and each spot it
 * binds by the binding's name, with that spot's actions. A spot that binds databases also gets `sql`, which asks each by the binding's name, and one that binds buckets `files`, which keeps files in each. A spot that runs by itself gets `runs`: `recent` gives the row that leads to its automatic runs, for a member who may see them. A spot with jobs gets `job`: `start` starts one by its name, and `waiting` gives
 * the row that leads to what waits for an answer.
 */
export type SpotEnv = Given & { [binding: string]: unknown }

const isObject = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** The env that `spot` gets in `call`, when it was reached by `reach` with the caller's own settings in `fields`. */
export function spotEnv(call: Call, spot: Spot, reach: Reach, fields: Field[] = []): SpotEnv {
  const { id, facts, jobs } = spot
  const { server: { config, spots, env, engine }, caller, ip } = call
  const settings = new CallSettings(facts.settings, config.settings[id] ?? {}, fields, env)
  const databases = Object.entries(facts.databases ?? {})
  const buckets = Object.entries(facts.files ?? {})
  let count = 0
  const next = () => `${reach.call}.${++count}`
  const actionsOf = (other: Spot) => Object.fromEntries(other.actions.map((action) => [action, async (input: Record<string, unknown> = {}) => {
    const outputs = await call.run(other, input, { call: next(), action, through: id })
    return isObject(outputs) ? outputs : null
  }]))
  const own = new SpotJobs(call.server, caller, spot)
  return {
    ...Object.fromEntries(Object.entries(facts.bindings).map(([name, other]) => [name, actionsOf(spots[other])])),
    call: { id: reach.call },
    caller: { ...caller, roles: [...caller.roles] },
    limit: async () => ip === undefined || (await env.LIMIT.limit({ key: `${id}/${ip}` })).success,
    settings: settings.values,
    setting: { get: async (name: string) => settings.get(name) },
    ...(databases.length ? { sql: Object.fromEntries(databases.map(([name, database]) => [name, sqlOf(name, config.databases?.[database] ?? database, env, engine)])) } : {}),
    ...(buckets.length ? { files: Object.fromEntries(buckets.map(([name, bucket]) => [name, filesOf(name, id, () => Bucket.in(env, bucket, config.files?.[bucket] ?? ''))])) } : {}),
    ...(spot.automatic.length ? { runs: { recent: () => new SpotRuns(call.server, caller, spot).recent() } } : {}),
    ...(jobs.length ? { job: { start: (name, input, more) => own.start(name, input, { ...reach, call: next() }, { ...more, ...(caller.spot === undefined ? {} : { run: reach.call }) }), waiting: () => own.waiting() } satisfies Given['job'] } : {}),
  }
}
