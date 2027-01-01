import type { EntityFacts } from './entities/entity.ts'

/** A role: the names of its members, and what they may run: `*`, a spot, or one action as `<spot>.<action>`. */
export type Role = { members: string[]; can: string[] }

/** A value of `server.toml`: a text, or the variable of the server that holds it, with what it is without one. */
export type Value = string | { env: string; default?: string }

/**
 * What `server.toml` says: the server's public address, when a proxy hides it, each member's account
 * id or hex key by name, or each of them, each role by name, the settings it gives each spot, the variable or the Hyperdrive that holds each
 * database by name, the variable that holds the address of each bucket of files by name, the time zone of its schedules, UTC when it doesn't say, the things that several of its spots know about, by name, and where its log goes, stdout when it doesn't say.
 */
export type Config = {
  entities?: Record<string, EntityFacts>
  url?: Value
  members: Record<string, string | string[]>
  roles: Record<string, Role>
  settings: Record<string, Record<string, Value>>
  databases?: Record<string, string>
  files?: Record<string, string>
  timezone?: string
  log?: Value
}

/** The text of `value`, read from the variables of `env` when it names one. */
export function textOf(value: Value, env: object): string | undefined {
  if (typeof value === 'string') return value
  return (env as Record<string, string | undefined>)[value.env] || value.default
}

/** The names of the variables that `config` takes values from, less its databases. */
export function variablesOf({ url, settings, files, log }: Config): string[] {
  const values = [url, log, ...Object.values(settings).flatMap((given) => Object.values(given))]
  return [...new Set([...values.flatMap((value) => (typeof value === 'object' ? [value.env] : [])), ...Object.values(files ?? {})])]
}

/** The role that everyone holds, with no signature. */
export const ANYONE = 'anyone'
