import { schnorr } from '@noble/curves/secp256k1.js'
import { bytesToHex, hexToBytes } from '@noble/hashes/utils.js'
import { hexFrom } from './base32.ts'
import { Conversation } from './conversation.ts'
import { eventId, type NostrEvent } from './event.ts'

/** An event before its key signs it. */
type Draft = Pick<NostrEvent, 'created_at' | 'kind' | 'tags' | 'content'>

/** A signing key, from its 32-byte secret. */
export class Key {
  readonly pubkey: string
  private readonly secret: Uint8Array

  constructor(secret: Uint8Array) {
    this.secret = secret
    this.pubkey = bytesToHex(schnorr.getPublicKey(secret))
  }

  /** The key of a 64-character hex secret. */
  static fromHex(secret: string): Key {
    return new Key(hexToBytes(secret.trim()))
  }

  /** A new key of random bytes. */
  static random(): Key {
    return new Key(crypto.getRandomValues(new Uint8Array(32)))
  }

  /** The secret of this key, in hex. */
  get secretHex(): string {
    return bytesToHex(this.secret)
  }

  /** The draft signed by this key. */
  sign(draft: Draft): NostrEvent {
    const id = eventId({ ...draft, pubkey: this.pubkey })
    return { ...draft, id, pubkey: this.pubkey, sig: bytesToHex(schnorr.sign(hexToBytes(id), this.secret)) }
  }

  /** What this key and the hex key `pubkey` say to each other. */
  conversation(pubkey: string): Conversation {
    return Conversation.between(this.secret, pubkey)
  }
}

const BECH32 = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l'
const NPUB = new RegExp(`^npub1[${BECH32}]{58}$`)
const GENERATOR = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3]

/** Whether the last six characters of the npub `key` are the bech32 checksum of the rest. */
function isChecked(key: string): boolean {
  const prefix = [...'npub'].map((char) => char.charCodeAt(0))
  const values = [...prefix.map((code) => code >> 5), 0, ...prefix.map((code) => code & 31), ...[...key.slice(5)].map((char) => BECH32.indexOf(char))]
  const sum = values.reduce((sum, value) => {
    const next = ((sum & 0x1ffffff) << 5) ^ value
    return GENERATOR.reduce((all, each, bit) => ((sum >>> (25 + bit)) & 1 ? all ^ each : all), next)
  }, 1)
  return sum === 1
}

/** The hex public key of `key`, given in hex or as an NIP-19 npub; a text that is no npub, such as one with a typo, stays as it is, so it is no one's key. */
export function hexKey(key: string): string {
  return NPUB.test(key) && isChecked(key) ? hexFrom(key.slice(5, -6), BECH32) : key
}
