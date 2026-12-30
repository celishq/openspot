/** A row of an answer, by the names of its columns. */
export type Row = Record<string, unknown>

/** Where a database is: a Hyperdrive binding, or its address with its password. */
export type DatabaseAddress = Hyperdrive | string

/** Asks the database at an address the query `text` with `values` for its `$1`, `$2` and so on, and gives the rows. */
export type DatabaseEngine = (address: DatabaseAddress, text: string, values: unknown[]) => Promise<Row[]>

/** Asks a database what a template says, and gives the rows. Each value goes beside the query, so none of it becomes SQL. */
export type Sql = (parts: TemplateStringsArray, ...values: unknown[]) => Promise<Row[]>

/** A database that didn't let the server in. */
export class Unreachable extends Error {}

/** The `env.sql.<name>` of a spot: asks the database that `variable` of `env` holds, through `engine`. */
export function sqlOf(name: string, variable: string, env: object, engine: DatabaseEngine | undefined): Sql {
  return async (parts, ...values) => {
    if (!Array.isArray(parts) || !Array.isArray(parts.raw)) throw new Error(`env.sql.${name} takes a template, such as env.sql.${name}\`select 1\`, so that no value becomes SQL.`)
    const address = (env as Record<string, DatabaseAddress | undefined>)[variable]
    if (!address || !engine) throw new Error(`This server has no ${variable}.`)
    try {
      return await engine(address, parts.reduce((text, part, index) => `${text}$${index}${part}`), values)
    } catch (error) {
      throw error instanceof Unreachable ? new Error(`The database ${name} didn't answer: ${error.message}`) : error
    }
  }
}
