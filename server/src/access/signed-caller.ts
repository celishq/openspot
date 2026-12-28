import { type Signer, verifiedSigner } from '../nostr/http.ts'
import { Refusal } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Caller } from './access.ts'

/** Who sent a request: the caller, the id of what they signed, and why their signature doesn't hold when it doesn't: then they are anyone. */
export type SignedCaller = { caller: Caller; signed?: string; fault?: Refusal }

/** Whether the key of `signer` is the newest of their account; true for a signer with no account. */
async function isNewest({ account }: Signer, { env: { ACCOUNTS } }: SpotServer): Promise<boolean> {
  return account === undefined || (await ACCOUNTS.get(ACCOUNTS.idFromName(account.id)).holds(account.keys))
}

/** The caller of `request` to `server`, by its signature when it has one. */
export async function signedCaller(request: Request, server: SpotServer): Promise<SignedCaller> {
  const { access } = server
  if (!request.headers.has('authorization')) return { caller: access.caller() }
  try {
    const signer = await verifiedSigner(request, { origin: server.originOf(request) })
    const caller = access.caller(signer)
    if (caller.name === undefined || (await isNewest(signer, server))) return { caller, signed: signer.id }
    return { caller: access.caller(), fault: new Refusal('The account replaced this key.', 403, 'replaced') }
  } catch (error) {
    if (error instanceof Refusal) return { caller: access.caller(), fault: new Refusal(error.message, 401) }
    throw error
  }
}
