import type { Caller } from '../access/access.ts'
import type { Field } from '../../frame/lines.ts'
import type { JobSteps } from '../jobs/job.ts'
import { checkedInputs } from './inputs.ts'
import { textsOf, type Types, typed } from './values.ts'

/**
 * The env that a spot's call gets: `call.id`, the same when the same signed request comes again, `caller`, who made it, `limit`, which answers false past 5 calls a minute to the spot from the
 * caller's IP, `settings`, each of its settings by name less the secrets, `setting.get`, which gives one, a secret too, and each spot it
 * binds by the binding's name, with that spot's actions. A spot with jobs also gets `job`: `start` starts one by its name, and `waiting` gives
 * the row that leads to what waits for an answer.
 */
export type AppEnv = {
  call: { id: string }
  caller: Caller
  limit: () => Promise<boolean>
  settings: Record<string, unknown>
  setting: { get: (name: string) => Promise<unknown> }
  job?: {
    start: (name: string, input: Record<string, unknown>, more?: { title?: string }) => Promise<Record<string, unknown>[]>
    waiting: () => Promise<Record<string, unknown>[]>
  }
  [binding: string]: unknown
}

/** The names of `AppEnv` that no binding takes. */
export const RESERVED = ['call', 'caller', 'limit', 'settings', 'setting', 'job']

/** A spot's function for each word: it takes the inputs and the call's env. */
export type Handlers = Record<string, (input: Record<string, unknown>, env: AppEnv) => unknown>

/** A spot's durable work, by name: each takes the input it was started with, and what it does its parts through. */
export type Jobs = Record<string, (input: Record<string, unknown>, job: JobSteps) => unknown>

/** What a `spot.toml` says of a spot that a server runs: the inputs of each action, its settings, the id of each spot it binds, its words and the `spot.toml` as served. */
export type SpotFacts = {
  inputs: Record<string, Types>
  settings: Types
  bindings: Record<string, string>
  toml: string
  title: string
  detail?: string
  icon?: string
}

/** A spot as the build serves it: its facts, and what its program exports. */
export type Served = SpotFacts & { handlers: Handlers | (Handlers & { jobs: Jobs }) }

/** A spot that a server runs: what its `spot.toml` says, and its function for each word. */
export class Spot {
  readonly id: string
  readonly facts: SpotFacts
  private readonly handlers: Handlers

  constructor(id: string, { handlers, ...facts }: Served) {
    this.id = id
    this.facts = facts
    this.handlers = handlers
  }

  /** The actions it declares. */
  get actions(): string[] {
    return Object.keys(this.facts.inputs)
  }

  /** The names of its jobs. */
  get jobs(): string[] {
    return Object.keys(this.work)
  }

  /** Runs its job `name` with `input`, each part through `steps`. */
  async runJob(name: string, input: Record<string, unknown>, steps: JobSteps): Promise<void> {
    if (!Object.hasOwn(this.work, name)) throw new Error(`${this.id} has no job ${name}.`)
    await this.work[name](input, steps)
  }

  /** Whether it has a function for `word`. */
  runs(word: string): boolean {
    return Object.hasOwn(this.handlers, word) && typeof this.handlers[word] === 'function'
  }

  /** The inputs of `word` that `fields` hold, each by the type its action declares; a required list with no value is empty. */
  inputs(word: string, fields: Field[]): Record<string, unknown> {
    const types = this.typesOf(word)
    const texts = textsOf(fields, 'input.')
    const empty = Object.entries(types).filter(([name, { type, required }]) => type.startsWith('[') && required && !texts.has(name)).map(([name]): [string, unknown] => [name, []])
    const given = [...texts].map(([name, each]): [string, unknown] => [name, Object.hasOwn(types, name) ? typed(each, types[name].type) : each.length === 1 ? each[0] : each])
    return Object.fromEntries([...empty, ...given])
  }

  /** The `input` of `word` with its defaults; throws a refusal when it lacks a required one, or one isn't of its type. */
  checked(word: string, input: Record<string, unknown>): Record<string, unknown> {
    return checkedInputs(word, input, this.typesOf(word))
  }

  /** What its function for `word` returns. */
  run(word: string, input: Record<string, unknown>, env: AppEnv): unknown {
    return this.handlers[word](input, env)
  }

  private get work(): Jobs {
    const { jobs } = this.handlers as { jobs?: unknown }
    return typeof jobs === 'object' && jobs !== null ? (jobs as Jobs) : {}
  }

  private typesOf(word: string): Types {
    return Object.hasOwn(this.facts.inputs, word) ? this.facts.inputs[word] : {}
  }
}
