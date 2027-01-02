import { AUTOMATIC } from '../automatic/words.ts'
import type { Size } from '../frame/html/card.ts'
import type { Field } from '../frame/lines.ts'
import type { JobSteps } from '../jobs/job.ts'
import { checkedInputs } from './inputs.ts'
import type { SpotEnv } from './spot-env.ts'
import { ITEMS, SpotToml } from './spot-toml.ts'
import { isFile, textsOf, type Types, typed } from './values.ts'

/** A spot's function for each word: it takes the inputs and the call's env. */
export type Handlers = Record<string, (input: Record<string, unknown>, env: SpotEnv) => unknown>

/** The words that a spot hears beside its actions and the events of `openspot.`. */
const WORDS = ['show', 'search', 'every', 'press', 'drag', 'command', ...AUTOMATIC]

/** A spot's durable work, by name: each takes the input it was started with, and what it does its parts through. */
export type Jobs = Record<string, (input: Record<string, unknown>, job: JobSteps) => unknown>

/** What a `spot.toml` says of a spot that a server runs: the inputs of each action, its settings, the id of each spot and the name of each database and each bucket it binds, its words, the sizes of its card and the `spot.toml` as served. */
export type SpotFacts = {
  inputs: Record<string, Types>
  settings: Types
  bindings: Record<string, string>
  databases?: Record<string, string>
  files?: Record<string, string>
  toml: string
  title: string
  detail?: string
  icon?: string
  sizes?: Size[]
  /** The lines of cron at which it runs by itself. */
  schedule?: string[]
  /** The words that it hears by itself. */
  automatic?: string[]
  /** Whether a search asks it. */
  isSearched?: boolean
}

/** A spot as the build serves it: its facts, and what its program exports. */
export type Served = SpotFacts & { handlers: Handlers | (Handlers & { jobs: Jobs }) }

const tomls = new WeakMap<SpotFacts, SpotToml>()

/** A spot that a server runs: what its `spot.toml` says, and its function for each word. */
export class Spot {
  readonly id: string
  readonly facts: SpotFacts
  private readonly handlers: Handlers
  private readonly served: Served

  constructor(id: string, served: Served) {
    const { handlers, ...facts } = served
    this.id = id
    this.served = served
    this.facts = facts
    this.handlers = handlers
  }

  /** What its `spot.toml` says, read once for every call. */
  get toml(): SpotToml {
    const read = tomls.get(this.served) ?? new SpotToml(this.facts.toml)
    tomls.set(this.served, read)
    return read
  }

  /** The actions it declares. */
  get actions(): string[] {
    return Object.keys(this.facts.inputs)
  }

  /** The names of its jobs. */
  get jobs(): string[] {
    return Object.keys(this.work)
  }

  /** The words that it hears by itself. */
  get automatic(): string[] {
    return this.facts.automatic ?? []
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

  /** Whether a call may name `word`: an action it declares, or a word or an event that every spot may hear. */
  answers(word: string): boolean {
    return this.actions.includes(word) || WORDS.includes(word) || word.startsWith('openspot.')
  }

  /** Whether `word` takes a file as its input `name`. */
  takesFile(word: string, name: string): boolean {
    return this.fileInputs(word).includes(name)
  }

  /** The inputs of `word` that take a file, or a list of them. */
  fileInputs(word: string): string[] {
    return Object.entries(this.typesOf(word)).filter(([, { type }]) => isFile(type)).map(([name]) => name)
  }

  /** The `input` of `word` as the log may keep it: without each input declared private or a secret. */
  logged(word: string, input: Record<string, unknown>): Record<string, unknown> {
    const hidden = Object.entries(this.typesOf(word)).filter(([, { type, private: isPrivate }]) => isPrivate || /^\[?secret\b/.test(type)).map(([name]) => name)
    return Object.fromEntries(Object.entries(input).filter(([name]) => !hidden.some((each) => name === each || name.startsWith(`${each}.`))))
  }

  /** The inputs of `word` that `fields` hold, each by the type its action declares; a required list with no value is empty. */
  inputs(word: string, fields: Field[]): Record<string, unknown> {
    const types = this.typesOf(word)
    const texts = textsOf(fields, 'input.')
    const empty = Object.entries(types).filter(([name, { type, required }]) => type.startsWith('[') && required && !texts.has(name)).map(([name]): [string, unknown] => [name, []])
    const given = [...texts].map(([name, each]): [string, unknown] => [name, name === ITEMS ? each : Object.hasOwn(types, name) ? typed(each, types[name].type) : each.length === 1 ? each[0] : each])
    return Object.fromEntries([...empty, ...given])
  }

  /** The `input` of `word` with its defaults; throws a refusal when it lacks a required one, or one isn't of its type. */
  checked(word: string, input: Record<string, unknown>): Record<string, unknown> {
    return checkedInputs(word, input, this.typesOf(word))
  }

  /** What its function for `word` returns. */
  run(word: string, input: Record<string, unknown>, env: SpotEnv): unknown {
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
