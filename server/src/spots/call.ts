import { Refusal, refusalOf } from '../refusal.ts'
import type { Caller } from '../access/access.ts'
import type { Field } from '../frame/lines.ts'
import type { Entry } from '../log.ts'
import type { SpotServer } from '../spot-server.ts'
import { CallSettings } from './settings.ts'
import { SpotJobs } from '../jobs/spot-jobs.ts'
import type { AppEnv, Spot } from './spot.ts'

const isObject = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null && !Array.isArray(value)

/** How a spot is reached: the id of the call, the caller's own settings, the spot that called when it wasn't the person, and the action that runs. */
type Way = { id: string; fields?: Field[]; through?: string; action?: string }

/** One person's call to a server, which each spot it reaches runs as the same person. */
export class Call {
  private readonly server: SpotServer
  private readonly caller: Caller
  private readonly ip: string

  constructor(server: SpotServer, caller: Caller, ip: string) {
    this.server = server
    this.caller = caller
    this.ip = ip
  }

  /**
   * What `word` of `spot` returns for `input`, reached by `way`; throws a refusal for one the caller may not run, or for inputs that aren't as declared. The log gets each action.
   */
  async run(spot: Spot, word: string, input: Record<string, unknown>, way: Way): Promise<unknown> {
    if (!spot.runs(word)) return undefined
    const start = Date.now()
    const write = (status: Entry['status'], error?: unknown) => {
      if (!spot.actions.includes(word)) return
      const { account, name } = this.caller
      const why = error === undefined ? undefined : error instanceof Error ? error.message : String(error)
      this.server.log.write({ time: new Date(start).toISOString(), call: way.id, spot: spot.id, action: word, through: way.through, account, name, inputs: input, status, error: why, ms: Date.now() - start })
    }
    try {
      if (!this.server.access.allows(this.caller, spot.id, word, way.through)) throw new Refusal(`You can't run ${spot.id}.${word} on this server.`, 403)
      const outputs = await spot.run(word, spot.checked(word, input), this.envOf(spot, { ...way, action: word }))
      write('done')
      return outputs
    } catch (error) {
      write(refusalOf(error) ? 'refused' : 'failed', error)
      throw error
    }
  }

  /** The env that `spot` gets when it's reached by `way`. */
  envOf(spot: Spot, { id: call, fields = [], action = '', through }: Way): AppEnv {
    const { id, facts } = spot
    const { config, spots, env } = this.server
    const settings = new CallSettings(facts.settings, config.settings[id] ?? {}, fields, env)
    let count = 0
    const next = (): Way => ({ id: `${call}.${++count}`, through: id })
    return {
      ...Object.fromEntries(Object.entries(facts.bindings).map(([name, other]) => [name, this.actionsOf(spots[other], next)])),
      call: { id: call },
      caller: { ...this.caller, roles: [...this.caller.roles] },
      limit: async () => (await env.LIMIT.limit({ key: `${id}/${this.ip}` })).success,
      settings: settings.values,
      setting: { get: async (name: string) => settings.get(name) },
      ...(spot.jobs.length ? { job: this.jobsOf(spot, { action, through }, next) } : {}),
    }
  }

  private jobsOf(spot: Spot, by: { action: string; through?: string }, next: () => Way): AppEnv['job'] {
    const jobs = new SpotJobs(this.server, this.caller, spot)
    return { start: (name, input, more = {}) => jobs.start(name, input, { ...more, ...by, call: next().id }), waiting: () => jobs.waiting() }
  }

  /** Each action of `spot` as a function of its inputs, each call reached by the `next` way, which answers its outputs, or null when it has none. */
  private actionsOf(spot: Spot, next: () => Way) {
    return Object.fromEntries(spot.actions.map((action) => [action, async (input: Record<string, unknown> = {}) => {
      const outputs = await this.run(spot, action, input, next())
      return isObject(outputs) ? outputs : null
    }]))
  }
}
