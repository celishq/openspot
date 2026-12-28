import { WorkflowEntrypoint, type WorkflowEvent, type WorkflowStep } from 'cloudflare:workers'
import { NonRetryableError } from 'cloudflare:workflows'
import { Access, type Caller } from '../access/access.ts'
import { type Config, textOf } from '../config.ts'
import type { Env } from '../env.ts'
import { Log } from '../log.ts'
import { refusalOf } from '../refusal.ts'
import { Call, type Home } from '../spots/call.ts'
import { type AppEnv, type Served, Spot } from '../spots/spot.ts'
import { millisecondsOf } from './duration.ts'
import type { Job as Kept, JobBook } from './job-book.ts'

const RETRIES = { limit: 3, delay: '5 seconds', backoff: 'exponential' } as const
const EXPIRES = '24 hours'

/** What a job of a spot does its work through. Each part is done once: after a restart, a job goes on from the first part that isn't done. */
export type JobSteps = {
  /** Runs `work` as the part `name`, and again when it fails with no `status`; `env.call.id` stays the same each time. */
  step: <Result>(name: string, work: (env: AppEnv) => Result | Promise<Result>) => Promise<Result>
  /** Waits until another member who may run `action` approves what `show` says; a no, or no answer in `expires`, ends the job. */
  approval: (action: string, ask?: { show?: Record<string, unknown>; expires?: string }) => Promise<{ by: string }>
}

/** Why `error` ended a job, without the name that the workflow puts before the words of an error from a step. */
const whyOf = (error: unknown) => (error instanceof Error ? error.message : String(error)).replace(/^(?:\w*Error: )+/, '')

/** Ends a job that a person's answer, or no answer, has ended already. */
class Ended extends NonRetryableError {}

/** The workflow that runs the jobs of the spots of `served`, each as the member who started it, as `config` says. */
export function jobOf(config: Config, served: Record<string, Served>): new (ctx: ExecutionContext, env: Env) => WorkflowEntrypoint<Env> {
  const access = new Access(config)
  const spots = Object.fromEntries(Object.entries(served).map(([id, one]) => [id, new Spot(id, one)]))

  return class Job extends WorkflowEntrypoint<Env> {
    async run({ instanceId: id }: WorkflowEvent<unknown>, step: WorkflowStep): Promise<void> {
      const job: Kept | null = JSON.parse(await step.do('read the job', async () => JSON.stringify((await this.book.find(id)) ?? null)))
      if (!job) throw new NonRetryableError(`There is no job ${id}.`)
      try {
        await spots[job.spot].runJob(job.name, JSON.parse(job.input), this.steps(job, step))
        await step.do('end the job', () => this.end(job))
      } catch (error) {
        const why = whyOf(error)
        await step.do('end the job as failed', () => this.end(job, why))
      }
    }

    private get book(): DurableObjectStub<JobBook> {
      const { JOB_BOOK } = this.env
      if (!JOB_BOOK) throw new NonRetryableError('This server has no JOB_BOOK.')
      return JOB_BOOK.get(JOB_BOOK.idFromName('jobs'))
    }

    private get home(): Home {
      return { config, spots, access, env: this.env, log: new Log((config.log && textOf(config.log, this.env)) ?? 'stdout', (work) => this.ctx.waitUntil(work)) }
    }

    /** The member who started `job` with the roles they have now; throws when they may no longer run the action that started it. */
    private callerOf({ asker, spot, action }: Kept): Caller {
      const caller = access.member(asker)
      if (!caller || !access.allows(caller, spot, action)) throw new NonRetryableError(`${asker} can't run ${spot}.${action} on this server any more.`)
      return caller
    }

    private steps(job: Kept, step: WorkflowStep): JobSteps {
      const spot = spots[job.spot]
      const names = new Set<string>()
      let round = 0
      let ended: Ended | undefined
      return {
        step: async <Result>(name: string, work: (env: AppEnv) => Result | Promise<Result>) => {
          if (ended) throw ended
          if (names.has(name)) throw new NonRetryableError(`The job ${job.name} has two parts named ${name}.`)
          names.add(name)
          const done = await step.do(name, { retries: RETRIES }, async () => {
            const env = new Call(this.home, this.callerOf(job), 'job').envOf(spot, { id: `${job.id}.${name}`, action: job.action })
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
          const wait = millisecondsOf(expires)
          const turn = ++round
          if (!spot.actions.includes(action)) throw new NonRetryableError(`${spot.id} declares no action ${action}, so no role can name it.`)
          await step.do(`ask ${turn}`, async () => {
            await this.book.wait(job.id, { approval: action, shown: JSON.stringify(show), due: Date.now() + wait })
          })
          try {
            await step.waitForEvent(`answer ${turn}`, { type: `answer-${turn}`, timeout: wait })
          } catch {}
          const now = await step.do(`read answer ${turn}`, async () => {
            const read = await this.book.lapse(job.id, turn)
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

    private async end(job: Kept, why?: string): Promise<void> {
      const ended = await this.book.end(job.id, why)
      const isRefused = ended !== undefined && ['rejected', 'withdrawn', 'expired'].includes(ended.state)
      this.home.log.write({
        time: new Date().toISOString(), call: job.id, spot: job.spot, action: job.name, name: job.asker, inputs: JSON.parse(job.input),
        status: ended?.state === 'done' ? 'done' : isRefused ? 'refused' : 'failed', error: isRefused ? ended.state : why, ms: Date.now() - job.started,
      })
    }
  }
}
