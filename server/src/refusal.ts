/** What a refusal says, as plain data, which a call to a Durable Object can give back. */
export type Refused = { status: number; error: string; reason?: string }

/** Why a call or a record is refused, with the status its answer gives and a reason word where the caller can act on it. */
export class Refusal extends Error {
  readonly status: number
  readonly reason?: string

  constructor(message: string, status = 400, reason?: string) {
    super(message)
    this.status = status
    this.reason = reason
  }

  /** The answer to the call, as JSON. */
  answer(): Response {
    return refused({ status: this.status, error: this.message, reason: this.reason })
  }
}

/** The answer to a call that is refused, as JSON. */
export const refused = ({ status, error, reason }: Refused) => Response.json({ error, reason }, { status })

/** The refusal that `error` is: one of the server's, or an error with a numeric `status`, as a spot throws one; none for any other. */
export function refusalOf(error: unknown): Refusal | undefined {
  if (error instanceof Refusal) return error
  if (error instanceof Error && 'status' in error && typeof error.status === 'number') return new Refusal(error.message, error.status)
  return undefined
}
