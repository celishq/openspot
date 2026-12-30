import type { Entry } from '../log.ts'
import { type Refusal, refusalOf } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import { Call } from '../spots/call.ts'
import type { Spot } from '../spots/spot.ts'
import { spotEnv } from '../spots/spot-env.ts'

/** What wakes a spot with no person: the id of the run, the word, what the spot gets, what the log keeps of that, and the address that it came from. */
export type Wake = { id: string; word: string; input: unknown; inputs?: Record<string, unknown>; ip?: string }

/** How a run ended, with what the spot gave, or why it gave nothing, as a refusal when the spot threw one. */
export type Outcome<Result> = { state: Entry['status']; result?: Result; error?: string; refusal?: Refusal }

/** Runs the function of `spot` that `wake` names as the spot itself, and writes how it ended, as `outcomeOf` reads its result, to the log. */
export async function automaticRun<Result>(server: SpotServer, spot: Spot, { id, word, input, inputs = {}, ip = word }: Wake, outcomeOf: (result: unknown) => Promise<Outcome<Result>>): Promise<Outcome<Result>> {
  const start = Date.now()
  const caller = server.access.spot(spot.id)
  const reach = { call: id, action: word }
  let outcome: Outcome<Result>
  try {
    if (!spot.runs(word)) throw new Error(`${spot.id} has no function ${word}.`)
    outcome = await outcomeOf(await spot.run(word, input as Record<string, unknown>, spotEnv(new Call(server, caller, ip), spot, reach)))
  } catch (error) {
    const refusal = refusalOf(error)
    outcome = { state: refusal ? 'refused' : 'failed', refusal, error: error instanceof Error ? error.message : String(error) }
  }
  server.log.write(start, { ...reach, spot: spot.id, name: caller.name, inputs }, outcome.state, outcome.error)
  return outcome
}
