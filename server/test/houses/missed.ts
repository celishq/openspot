import { readdirSync } from 'node:fs'
import { join } from 'node:path'
import { DatabaseSync } from 'node:sqlite'

/** How many lines of schedules the folder `data` of a server keeps. */
export const linesIn = (data: string) => each(data, (database) => Number(database.prepare('SELECT count(*) AS count FROM lines').get()?.count)).reduce((sum, count) => sum + count, 0)

/** Makes each line of the schedules that the folder `data` of a stopped server keeps due `time` milliseconds earlier, as if the server was away for so long. */
export function missed(data: string, time: number): void {
  each(data, (database) => database.prepare('UPDATE lines SET due = due - ?').run(time))
}

/** What `read` gives for each database in the folder `data` that holds the lines of a schedule. */
function each<Result>(data: string, read: (database: DatabaseSync) => Result): Result[] {
  return readdirSync(data, { recursive: true }).map(String).filter((name) => name.endsWith('.sqlite')).flatMap((name) => {
    const database = new DatabaseSync(join(data, name))
    try {
      return database.prepare("SELECT 1 FROM sqlite_master WHERE name = 'lines'").get() ? [read(database)] : []
    } finally {
      database.close()
    }
  })
}
