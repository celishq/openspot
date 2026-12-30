import { WorkflowEntrypoint, type WorkflowEvent, type WorkflowStep } from 'cloudflare:workers'
import { NonRetryableError } from 'cloudflare:workflows'
import type { Caller } from '../access/access.ts'
import type { Config } from '../config.ts'
import type { DatabaseEngine } from '../databases/sql.ts'
import type { Env } from '../env.ts'
import { refusalOf } from '../refusal.ts'
import { SpotServer } from '../spot-server.ts'
import { Call } from '../spots/call.ts'
import type { Served } from '../spots/spot.ts'
import { type SpotEnv, spotEnv } from '../spots/spot-env.ts'
import { secondsOf } from '../time.ts'
import type { JobRecord } from './job-records.ts'
import { jobRecordsOf } from './spot-jobs.ts'

const RETRIES = { limit: 3, delay: '5 seconds', backoff: 'exponential' } as const
const EXPIRES = '24h'

/** What a job of a spot does its work through. Each part is done once: after a restart, a job goes on from the first part that isn't done. */
export type JobSteps = {
  /** Runs `work` as the part `name`, and again when it fails with no `status`; `env.call.id` stays the same each time. */
  step: <Result>(name: string, work: (env: SpotEnv) => Result | Promise<Result>) => Promise<Result>
  /** Waits until another member who may run `action` approves what `show` says; a no, or no answer in `expires`, ends the job. */
  approval: (action: string, ask?: { show?: Record<string, unknown>; expires?: string }) => Promise<{ by: string }>
}

/** Why `error` ended a job, without the name that the workflow puts before the words of an error from a step. */
const whyOf = (error: unknown) => (error instanceof Error ? error.message : String(error)).replace(/^(?:\w*Error: )+/, '')

/** Ends a job that a person's answer, or no answer, has ended already. */
class Ended extends NonRetryableError {}

/** The workflow that runs the jobs of the spots of `served`, each as the member who started it, as `config` says, whose databases `engine` asks. */
export function jobOf(config: Config, served: Record<string, Served>, engine?: DatabaseEngine): new (ctx: ExecutionContext, env: Env) => WorkflowEntrypoint<Env> {
  return class Job extends WorkflowEntrypoint<Env> {
    async run({ instanceId: id }: WorkflowEvent<unknown>, step: WorkflowStep): Promise<void> {
      if (!this.env.JOB_RECORDS) throw new NonRetryableError('This server has no JOB_RECORDS.')
      const job: JobRecord | null = JSON.parse(await step.do('read the job', async () => JSON.stringify((await jobRecordsOf(this.env).find(id)) ?? null)))
      if (!job) throw new NonRetryableError(`There is no job ${id}.`)
      try {
        await this.server.spots[job.spot].runJob(job.name, JSON.parse(job.input), this.steps(job, step))
        await step.do('end the job', () => this.end(job))
      } catch (error) {
        const why = whyOf(error)
        await step.do('end the job as failed', () => this.end(job, why))
      }
    }

    private get server(): SpotServer {
      return new SpotServer(config, served, this.env, (work) => this.ctx.waitUntil(work), engine)
    }

    /** The member who started `job` with the roles they have now; throws when they may no longer run the action that started it. */
    private callerOf({ asker, spot, ...reach }: JobRecord): Caller {
      const { access } = this.server
      const caller = access.member(asker)
      if (!caller || !access.allows(caller, spot, reach)) throw new NonRetryableError(`${asker} can't run ${spot}.${reach.action} on this server any more.`)
      return caller
    }

    private steps(job: JobRecord, step: WorkflowStep): JobSteps {
      const spot = this.server.spots[job.spot]
      const names = new Set<string>()
      let round = 0
      let ended: Ended | undefined
      return {
        step: async <Result>(name: string, work: (env: SpotEnv) => Result | Promise<Result>) => {
          if (ended) throw ended
          if (names.has(name)) throw new NonRetryableError(`The job ${job.name} has two parts named ${name}.`)
          names.add(name)
          const done = await step.do(name, { retries: RETRIES }, async () => {
            const env = spotEnv(new Call(this.server, this.callerOf(job), 'job'), spot, { call: `${job.id}.${name}`, action: job.action })
            try {
              return JSON.stringify((await work(env)) ?? null)
            } catch (error) {
              const refusal = refusalOf(error)
              throw refusal ? new NonRetryableError(refusal.message) : error
            }
          })
          return JSON.parse(done) as Result
        },
        approval: async (action, { show = {}, expires = EXPIRES } = {}) => {
          const seconds = secondsOf(expires)
          if (seconds === undefined) throw new NonRetryableError(`expires takes a time such as 90s, 10m or 24h, and got ${expires}.`)
          const wait = seconds * 1000
          const turn = ++round
          if (!spot.actions.includes(action)) throw new NonRetryableError(`${spot.id} declares no action ${action}, so no role can name it.`)
          await step.do(`ask ${turn}`, async () => {
            await jobRecordsOf(this.env).wait(job.id, { approval: action, shown: JSON.stringify(show), due: Date.now() + wait })
          })
          try {
            await step.waitForEvent(`answer ${turn}`, { type: `answer-${turn}`, timeout: wait })
          } catch {}
          const now = await step.do(`read answer ${turn}`, async () => {
            const read = await jobRecordsOf(this.env).lapse(job.id, turn)
            return { state: read?.state, by: read?.judge ?? '' }
          })
          if (now.state !== 'running') {
            ended = new Ended(`It ended as ${now.state}.`)
            throw ended
          }
          return { by: now.by }
        },
      }
    }

    private async end(job: JobRecord, why?: string): Promise<void> {
      const ended = await jobRecordsOf(this.env).end(job.id, why)
      const isRefused = ended !== undefined && ['rejected', 'withdrawn', 'expired'].includes(ended.state)
      const status = ended?.state === 'done' ? 'done' : isRefused ? 'refused' : 'failed'
      this.server.log.write(job.started, { call: job.id, spot: job.spot, action: job.name, name: job.asker, inputs: this.server.spots[job.spot].logged(job.action, JSON.parse(job.input)) }, status, isRefused ? ended.state : why)
    }
  }
}
