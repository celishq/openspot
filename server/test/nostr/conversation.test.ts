import { sha256 } from '@noble/hashes/sha2.js'
import { bytesToHex, hexToBytes, utf8ToBytes } from '@noble/hashes/utils.js'
import { describe, expect, it } from 'vitest'
import { Conversation, paddedLength } from '../../src/nostr/conversation.ts'
import { Key } from '../../src/nostr/key.ts'
import vectors from './fixture/nip44.vectors.json'

const { valid, invalid } = vectors.v2
const sha = (text: string) => bytesToHex(sha256(utf8ToBytes(text)))
const held = (key: string) => new Conversation(hexToBytes(key))

describe('a conversation, by the published cases of NIP-44', () => {
  it('has the key of its two sides', () => {
    for (const { sec1, pub2, conversation_key } of valid.get_conversation_key) expect(bytesToHex(Conversation.between(hexToBytes(sec1), pub2).key)).toBe(conversation_key)
  })

  it('refuses a key that is not one', () => {
    for (const { sec1, pub2 } of invalid.get_conversation_key) expect(() => Conversation.between(hexToBytes(sec1), pub2)).toThrow()
  })

  it('pads a text to its length', () => {
    for (const [length, padded] of valid.calc_padded_len) expect(paddedLength(length)).toBe(padded)
  })

  it('locks and opens a text, from either side', () => {
    for (const { sec1, sec2, conversation_key, nonce, plaintext, payload } of valid.encrypt_decrypt) {
      const [one, two] = [Key.fromHex(sec1), Key.fromHex(sec2)]
      expect(bytesToHex(one.conversation(two.pubkey).key)).toBe(conversation_key)
      expect(one.conversation(two.pubkey).lock(plaintext, hexToBytes(nonce))).toBe(payload)
      expect(two.conversation(one.pubkey).open(payload)).toBe(plaintext)
    }
  })

  it('locks a long text', () => {
    for (const { conversation_key, nonce, pattern, repeat, plaintext_sha256, payload_sha256 } of valid.encrypt_decrypt_long_msg) {
      const text = pattern.repeat(repeat)
      expect(sha(text)).toBe(plaintext_sha256)
      expect(sha(held(conversation_key).lock(text, hexToBytes(nonce)))).toBe(payload_sha256)
    }
  })

  it('locks a text on each side of 64 KB', () => {
    const conversation = held('c41c775356fd92eadc63ff5a0dc1da211b268cbea22316767095b2871ea1412d')
    const nonce = hexToBytes(`${'0'.repeat(63)}1`)
    expect([65_535, 65_536, 65_537].map((length) => sha(conversation.lock('a'.repeat(length), nonce)))).toEqual([
      '6d8c2810d1e870fbaa1f0a0937126cca837a15f9260e27060c331d70a3c0bc84',
      'b7b4edb36ba92e267d322d56d9aebc22e7fa96ff52e3c12adc07f07a43cbc616',
      'eeb7c7c5373894ea2c1547cfd3ccb15d5a0b2d619da852e5c79df792dcc9e435',
    ])
  })

  it('opens nothing that was changed', () => {
    for (const { conversation_key, payload } of invalid.decrypt) expect(() => held(conversation_key).open(payload)).toThrow()
  })

  it('takes a text over 64 KB, and no empty one', () => {
    const conversation = Key.random().conversation(Key.random().pubkey)
    for (const length of [65_535, 65_536, 262_144]) expect(conversation.open(conversation.lock('a'.repeat(length)))).toHaveLength(length)
    expect(() => conversation.lock('')).toThrow()
  })
})
