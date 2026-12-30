import { Client } from 'pg'
import { type DatabaseAddress, type DatabaseEngine, Unreachable } from './sql.ts'

/** How long the server waits for a connection, and for an answer, in milliseconds. */
const LIMITS = { connectionTimeoutMillis: 10_000, query_timeout: 30_000 }

/** `address` for `pg`: each part of a Hyperdrive alone, since `workerd` leaves a password such as `p@ss` as it is in its `connectionString`, which is then no URL. */
const placeOf = (address: DatabaseAddress) => {
  if (typeof address === 'string') return { connectionString: address }
  const { host, port, user, password, database } = address
  return { host, port, user, password, database }
}

/** Asks a Postgres, on a connection of its own, since a Worker can't share one between calls; Hyperdrive keeps the real ones open. */
export const postgres: DatabaseEngine = async (address, text, values) => {
  const client = new Client({ ...placeOf(address), ...LIMITS })
  client.on('error', () => {})
  try {
    await client.connect().catch((error) => {
      throw new Unreachable(error instanceof Error ? error.message : String(error))
    })
    return (await client.query({ text, values, queryMode: 'extended' })).rows
  } finally {
    client.end().catch(() => {})
  }
}
