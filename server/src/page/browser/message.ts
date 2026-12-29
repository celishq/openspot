/** What `error` says to a person. */
export const messageOf = (error: unknown) => (error instanceof Error ? error.message : String(error))
