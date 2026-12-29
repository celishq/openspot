import { hexToBytes } from '@noble/hashes/utils.js'

/** The whole bytes that `text` writes in base 32 by `alphabet`, five bits a character, in hex. */
export function hexFrom(text: string, alphabet: string): string {
  let [hex, buffer, bits] = ['', 0, 0]
  for (const char of text) {
    buffer = ((buffer << 5) | alphabet.indexOf(char)) & 0xfff
    bits += 5
    if (bits < 8) continue
    bits -= 8
    hex += ((buffer >> bits) & 0xff).toString(16).padStart(2, '0')
  }
  return hex
}

/** The bytes that `hex` writes, in base 32 by `alphabet`, five bits a character, the last one filled up with zeros. */
export function base32Of(hex: string, alphabet: string): string {
  let [text, buffer, bits] = ['', 0, 0]
  for (const byte of hexToBytes(hex)) {
    buffer = ((buffer << 8) | byte) & 0xfff
    bits += 8
    while (bits >= 5) {
      bits -= 5
      text += alphabet[(buffer >> bits) & 31]
    }
  }
  return bits ? text + alphabet[(buffer << (5 - bits)) & 31] : text
}
