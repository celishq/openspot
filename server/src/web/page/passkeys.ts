import { type Passkeys, SALT } from '../client/session.ts'

const random = (size: number) => crypto.getRandomValues(new Uint8Array(size))
const encoded = (bytes: ArrayBuffer) => btoa(String.fromCharCode(...new Uint8Array(bytes)))
const decoded = (text: string) => Uint8Array.from(atob(text), (char) => char.charCodeAt(0))

const prf = { eval: { first: SALT } }
const NO_SECRET = "This passkey can't sign you in here. Use the latest Chrome, Edge or Safari, and a passkey that your computer or your phone keeps."

/** What a failed prompt means to the person who saw it. */
function plain(error: unknown): Error {
  if (error instanceof DOMException && error.name === 'NotAllowedError') return new Error('The passkey prompt was closed. Try again when you are ready.')
  return error instanceof Error ? error : new Error(String(error))
}

async function asked(id?: string): Promise<{ id: string; secret: Uint8Array }> {
  const credential = (await navigator.credentials.get({
    publicKey: { challenge: random(32), userVerification: 'required', allowCredentials: id ? [{ type: 'public-key', id: decoded(id) }] : [], extensions: { prf } },
  })) as PublicKeyCredential | null
  const first = credential?.getClientExtensionResults().prf?.results?.first
  if (!credential || !first) throw new Error(NO_SECRET)
  return { id: encoded(credential.rawId), secret: new Uint8Array(first as ArrayBuffer) }
}

/** The passkeys that the browser keeps for this server. */
export const passkeys: Passkeys = {
  async make(name) {
    try {
      const credential = (await navigator.credentials.create({
        publicKey: {
          challenge: random(32),
          rp: { name: `Openspot on ${location.hostname}` },
          user: { id: random(16), name, displayName: name },
          pubKeyCredParams: [{ type: 'public-key', alg: -7 }, { type: 'public-key', alg: -257 }],
          authenticatorSelection: { residentKey: 'required', userVerification: 'required' },
          extensions: { prf },
        },
      })) as PublicKeyCredential | null
      const made = credential?.getClientExtensionResults().prf
      if (!credential || !made || made.enabled === false) throw new Error(NO_SECRET)
      const id = encoded(credential.rawId)
      return made.results?.first ? { id, secret: new Uint8Array(made.results.first as ArrayBuffer) } : await asked(id)
    } catch (error) {
      throw plain(error)
    }
  },
  async ask(id) {
    try {
      return await asked(id)
    } catch (error) {
      throw plain(error)
    }
  },
}
