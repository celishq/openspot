import { Refusal } from '../nostr/refusal.ts'

/** The refusal that `error` is: one of the server's, or an error with a numeric `status`, as a spot throws one; none for any other. */
export function refusalOf(error: unknown): Refusal | undefined {
  if (error instanceof Refusal) return error
  if (error instanceof Error && 'status' in error && typeof error.status === 'number') return new Refusal(error.message, error.status)
  return undefined
}
