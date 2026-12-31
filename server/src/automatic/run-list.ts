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

const KEPT = 100

/** The last runs of one spot. Those that ended well, were refused and failed are counted apart, so many of one kind push out none of another. */
export class RunList {
  private readonly sql: SqlStorage

  constructor(sql: SqlStorage) {
    this.sql = sql
    sql.exec('CREATE TABLE IF NOT EXISTS runs (id TEXT PRIMARY KEY, word TEXT NOT NULL, state TEXT NOT NULL, started INTEGER NOT NULL, run TEXT NOT NULL)')
    sql.exec('CREATE INDEX IF NOT EXISTS runs_by_state ON runs (word, state, started)')
  }

  /** Keeps `run`, in place of what it was, and forgets the oldest ones of its word that ended as it did. */
  write(run: Run): Run {
    const { id, word, state, started } = run
    this.sql.exec('INSERT INTO runs (id, word, state, started, run) VALUES (?, ?, ?, ?, ?) ON CONFLICT (id) DO UPDATE SET state = excluded.state, run = excluded.run', id, word, state, started, JSON.stringify(run))
    if (state !== 'running') this.sql.exec('DELETE FROM runs WHERE id IN (SELECT id FROM runs WHERE word = ? AND state = ? ORDER BY started DESC, rowid DESC LIMIT -1 OFFSET ?)', word, state, KEPT)
    return run
  }

  find(id: string): Run | undefined {
    return this.read('SELECT run FROM runs WHERE id = ?', id)[0]
  }

  /** The runs that didn't end yet. */
  running(): Run[] {
    return this.read("SELECT run FROM runs WHERE state = 'running' ORDER BY started, rowid")
  }

  /** The last `count` runs of each way to end, of each of `words`, the newest first. */
  last(words: string[], count: number): Run[] {
    return this.read(
      `SELECT run FROM (SELECT run, started, rowid AS line, ROW_NUMBER() OVER (PARTITION BY word, state ORDER BY started DESC, rowid DESC) AS place
        FROM runs WHERE word IN (SELECT value FROM json_each(?))) WHERE place <= ? ORDER BY started DESC, line DESC`,
      JSON.stringify(words), count,
    )
  }

  private read(query: string, ...values: (string | number)[]): Run[] {
    return [...this.sql.exec<{ run: string }>(query, ...values)].map(({ run }) => JSON.parse(run))
  }
}
