import { hexToBytes } from '@noble/hashes/utils.js'
import { hexFrom } from './base32.ts'

const ALPHABET = 'ybndrfg8ejkmcpqxot1uwisza345h769'
const FORM = new RegExp(`^[${ALPHABET}]{51}[yo]$`)

/** 32 bytes, given in hex, as 52 lowercase letters and digits (z-base-32). */
export function addressOf(hex: string): string {
  let [text, buffer, bits] = ['', 0, 0]
  for (const byte of hexToBytes(hex)) {
    buffer = ((buffer << 8) | byte) & 0xfff
    bits += 8
    while (bits >= 5) {
      bits -= 5
      text += ALPHABET[(buffer >> bits) & 31]
    }
  }
  return text + ALPHABET[(buffer << (5 - bits)) & 31]
}

/** The 32 bytes that `address` writes, in hex, or none when it is no address. */
export function hexOf(address: string): string | undefined {
  return FORM.test(address) ? hexFrom(address, ALPHABET) : undefined
}
