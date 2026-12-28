import { base32Of, hexFrom } from './base32.ts'

const ALPHABET = 'ybndrfg8ejkmcpqxot1uwisza345h769'
const FORM = new RegExp(`^[${ALPHABET}]{51}[yo]$`)

/** 32 bytes, given in hex, as 52 lowercase letters and digits (z-base-32). */
export const addressOf = (hex: string) => base32Of(hex, ALPHABET)

/** The 32 bytes that `address` writes, in hex, or none when it is no address. */
export function hexOf(address: string): string | undefined {
  return FORM.test(address) ? hexFrom(address, ALPHABET) : undefined
}
