import type { Caller } from '../access/access.ts'
import type { Reach } from '../access/reach.ts'
import type { Field } from '../frame/lines.ts'
import type { Entry } from '../log.ts'
import { Refusal, refusalOf } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from './spot.ts'
import { SEARCH } from './spot-toml.ts'
import { spotEnv } from './spot-env.ts'

/** One person's call to a server, which each spot it reaches runs as the same person. */
export class Call {
  readonly server: SpotServer
  readonly caller: Caller
  readonly ip: string

  constructor(server: SpotServer, caller: Caller, ip: string) {
    this.server = server
    this.caller = caller
    this.ip = ip
  }

  /**
   * What the action or the word of `spot` that `reach` names returns for `input`, with the caller's own settings in `fields`; throws a refusal for one the caller may not run, or for inputs that aren't as declared. The log gets each action, and each search without its text.
   */
  async run(spot: Spot, input: Record<string, unknown>, reach: Reach, fields?: Field[]): Promise<unknown> {
    const { action } = reach
    if (!spot.runs(action)) return undefined
    const start = Date.now()
    const write = (status: Entry['status'], error?: string) => {
      const isSearch = action === SEARCH
      if (!isSearch && !spot.actions.includes(action)) return
      const { account, name } = this.caller
      this.server.log.write(start, { ...reach, spot: spot.id, account, name, inputs: isSearch ? {} : input }, status, isSearch ? undefined : error)
    }
    try {
      if (!this.server.access.allows(this.caller, spot.id, reach)) throw new Refusal(`You can't run ${spot.id}.${action} on this server.`, 403)
      const outputs = await spot.run(action, spot.checked(action, input), spotEnv(this, spot, reach, fields))
      write('done')
      return outputs
    } catch (error) {
      write(refusalOf(error) ? 'refused' : 'failed', error instanceof Error ? error.message : String(error))
      throw error
    }
  }
}
