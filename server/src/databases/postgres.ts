import { Client } from 'pg'
import { connectionTo } from './postgres-address.ts'
import { type DatabaseEngine, Unreachable } from './sql.ts'

/** How long the server waits for a connection, and for an answer, in milliseconds. */
const LIMITS = { connectionTimeoutMillis: 10_000, query_timeout: 30_000 }

/** Asks a Postgres, on a connection of its own, since a Worker can't share one between calls; Hyperdrive keeps the real ones open. */
export const postgres: DatabaseEngine = async (address, text, values) => {
  const client = new Client({ ...connectionTo(address), ...LIMITS })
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
