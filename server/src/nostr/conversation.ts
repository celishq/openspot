import { chacha20 } from '@noble/ciphers/chacha.js'
import { equalBytes } from '@noble/ciphers/utils.js'
import { secp256k1 } from '@noble/curves/secp256k1.js'
import { expand, extract } from '@noble/hashes/hkdf.js'
import { hmac } from '@noble/hashes/hmac.js'
import { sha256 } from '@noble/hashes/sha2.js'
import { concatBytes, hexToBytes, utf8ToBytes } from '@noble/hashes/utils.js'

const VERSION = 2
const LONG = 65_536

/** The length that NIP-44 pads a text of `length` bytes to. */
export function paddedLength(length: number): number {
  if (length <= 32) return 32
  const power = 2 ** (Math.floor(Math.log2(length - 1)) + 1)
  const chunk = power <= 256 ? 32 : power / 8
  return chunk * (Math.floor((length - 1) / chunk) + 1)
}

/** What two keys say to each other, locked by NIP-44, version 2: either side opens what the other locks. */
export class Conversation {
  readonly key: Uint8Array

  constructor(key: Uint8Array) {
    this.key = key
  }

  /** The conversation of the holder of `secret` with the hex key `pubkey`; throws when either is no key. */
  static between(secret: Uint8Array, pubkey: string): Conversation {
    const shared = secp256k1.getSharedSecret(secret, hexToBytes(`02${pubkey}`)).subarray(1, 33)
    return new Conversation(extract(sha256, shared, utf8ToBytes('nip44-v2')))
  }

  /** `text`, at least one byte, as a payload that only the two sides open. */
  lock(text: string, nonce = crypto.getRandomValues(new Uint8Array(32))): string {
    const { cipher, iv, mac } = this.keys(nonce)
    const locked = chacha20(cipher, iv, padded(utf8ToBytes(text)))
    return base64(concatBytes(new Uint8Array([VERSION]), nonce, locked, hmac(sha256, mac, concatBytes(nonce, locked))))
  }

  /** The text of `payload`; throws when the other side did not lock it, or it was changed. */
  open(payload: string): string {
    if (payload.startsWith('#')) throw new Error('The payload has an unknown version.')
    if (payload.length < 132) throw new Error('The payload is too short.')
    const bytes = Uint8Array.from(atob(payload), (char) => char.charCodeAt(0))
    if (bytes.length < 99) throw new Error('The payload is too short.')
    if (bytes[0] !== VERSION) throw new Error('The payload has an unknown version.')
    const [nonce, locked, sum] = [bytes.subarray(1, 33), bytes.subarray(33, -32), bytes.subarray(-32)]
    const { cipher, iv, mac } = this.keys(nonce)
    if (!equalBytes(hmac(sha256, mac, concatBytes(nonce, locked)), sum)) throw new Error('The payload was changed, or is for another key.')
    return new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(unpadded(chacha20(cipher, iv, locked)))
  }

  private keys(nonce: Uint8Array) {
    const all = expand(sha256, this.key, nonce, 76)
    return { cipher: all.subarray(0, 32), iv: all.subarray(32, 44), mac: all.subarray(44) }
  }
}

function padded(text: Uint8Array): Uint8Array {
  if (text.length === 0) throw new Error('The text is empty.')
  const start = text.length < LONG ? 2 : 6
  const bytes = new Uint8Array(start + paddedLength(text.length))
  const view = new DataView(bytes.buffer)
  if (start === 2) view.setUint16(0, text.length)
  else view.setUint32(2, text.length)
  bytes.set(text, start)
  return bytes
}

function unpadded(bytes: Uint8Array): Uint8Array {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength)
  const short = view.getUint16(0)
  const [start, length] = short ? [2, short] : [6, view.getUint32(2)]
  if ((start === 6 && length < LONG) || bytes.length !== start + paddedLength(length)) throw new Error('The padding of the payload is wrong.')
  return bytes.subarray(start, start + length)
}

function base64(bytes: Uint8Array): string {
  let text = ''
  for (let at = 0; at < bytes.length; at += 32_768) text += String.fromCharCode(...bytes.subarray(at, at + 32_768))
  return btoa(text)
}
