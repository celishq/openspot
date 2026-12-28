/** One action that a server ran or refused: the id of the call, who called it, through which spot, with what, and how it ended. */
export type Entry = {
  time: string
  call: string
  spot: string
  action: string
  through?: string
  account?: string
  name?: string
  inputs: Record<string, unknown>
  status: 'done' | 'refused' | 'failed'
  error?: string
  ms: number
}

/** Where a server writes a line of JSON for each action: `stdout`, or an `https` address that takes each line as a POST. */
export class Log {
  private readonly to: string
  private readonly wait: (work: Promise<unknown>) => void

  constructor(to: string, wait: (work: Promise<unknown>) => void) {
    if (!Log.takes(to)) throw new Error('The log of server.toml goes to stdout or an https address.')
    this.to = to
    this.wait = wait
  }

  /** Whether a log can go to `to`. */
  static takes(to: string): boolean {
    return to === 'stdout' || (to.startsWith('https://') && URL.canParse(to))
  }

  /** Writes `entry`; one that its address doesn't take goes to stdout with why. */
  write(entry: Entry): void {
    if (this.to === 'stdout') console.log(JSON.stringify(entry))
    else this.wait(this.send(entry))
  }

  private async send(entry: Entry): Promise<void> {
    const body = JSON.stringify(entry)
    try {
      const { ok, status } = await fetch(this.to, { method: 'POST', headers: { 'content-type': 'application/json' }, body })
      if (!ok) throw new Error(`it answered ${status}`)
    } catch (error) {
      console.error(`The log's address took no line: ${error instanceof Error ? error.message : String(error)}.`)
      console.log(body)
    }
  }
}
