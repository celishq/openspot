import type { Caller } from '../access/access.ts'
import type { Reach } from '../access/reach.ts'
import { bucketOf } from '../files/upload-link.ts'
import { Upload } from '../files/upload.ts'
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
  /** The address that it came from; none for what no request started. */
  readonly ip?: string

  constructor(server: SpotServer, caller: Caller, ip?: string) {
    this.server = server
    this.caller = caller
    this.ip = ip
  }

  /**
   * What the action or the word of `spot` that `reach` names returns for `input`, with the caller's own settings in `fields`; throws a refusal for one the caller may not run, or for inputs that aren't as declared. An action that a member signed runs once, so a copy of the request is refused. The log gets each action without its private inputs, and each search without its text.
   */
  async run(spot: Spot, input: Record<string, unknown>, reach: Reach, fields?: Field[]): Promise<unknown> {
    const { action } = reach
    if (!spot.runs(action)) return undefined
    if (!spot.answers(action)) throw new Refusal(`${spot.id} has no action ${action}.`, 404)
    const start = Date.now()
    const write = (status: Entry['status'], error?: string) => {
      const isSearch = action === SEARCH
      if (!isSearch && !spot.actions.includes(action)) return
      const { account, name } = this.caller
      this.server.log.write(start, { ...reach, spot: spot.id, account, name, inputs: isSearch ? {} : spot.logged(action, input) }, status, isSearch ? undefined : error)
    }
    try {
      if (!this.server.access.allows(this.caller, spot.id, reach)) throw new Refusal(`You can't run ${spot.id}.${action} on this server.`, 403)
      const checked = await this.withFiles(spot, action, spot.checked(action, input))
      if (!(await this.isFirst(spot, reach))) throw new Refusal('This request was used already. Look at what it did, then try again.', 409)
      const outputs = await spot.run(action, checked, spotEnv(this, spot, reach, fields))
      write('done')
      return outputs
    } catch (error) {
      write(refusalOf(error) ? 'refused' : 'failed', error instanceof Error ? error.message : String(error))
      throw error
    }
  }

  /** The `input` of `action` with each file that the caller sent as its name, its bytes and its type; throws a refusal for one that isn't there. */
  private async withFiles(spot: Spot, action: string, input: Record<string, unknown>): Promise<Record<string, unknown>> {
    const names = spot.fileInputs(action).filter((name) => input[name] !== undefined)
    const bucket = names.length ? bucketOf(this.server, spot) : undefined
    if (!bucket) return input
    const found = (text: unknown) => Upload.of(text)?.sent(bucket, spot.id)
    const files = names.map(async (name) => [name, Array.isArray(input[name]) ? await Promise.all(input[name].map(found)) : await found(input[name])])
    return { ...input, ...Object.fromEntries(await Promise.all(files)) }
  }

  /** Whether `reach` is no copy of an action that the member signed before; what a spot calls, and what changes nothing, is none. */
  private async isFirst(spot: Spot, { call, action, through }: Reach): Promise<boolean> {
    const { ACCOUNTS } = this.server.env
    if (through !== undefined || this.caller.name === undefined || !spot.actions.includes(action)) return true
    return ACCOUNTS.get(ACCOUNTS.idFromName(`member/${this.caller.name}`)).takes(call)
  }
}
