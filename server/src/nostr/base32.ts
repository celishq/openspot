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
