import { describe, expect, it, vi } from 'vitest'
import { hexKey, Key, npub } from '../../src/nostr/key.ts'
import { answerOf } from '../../src/frame/answer.ts'
import { commandOf, wordsOf } from '../../src/frame/command.ts'
import { counted, left } from '../../src/frame/countdown.ts'
import { actionsSheet } from '../../src/page/spot/actions.ts'
import { SpotToml } from '../../src/spots/spot-toml.ts'
import { bodyOf } from '../../src/page/remote-spots.ts'
import { FRESH, keyOf, Session } from '../../src/page/sign-in/session.ts'

describe('an answer', () => {
  it('is what its first line says, and a list of blocks with no head is a frame', () => {
    expect(answerOf('form=refund\n\nfield=order\n').kind).toBe('form')
    expect(answerOf('item=a\n')).toEqual({ kind: 'frame', text: 'frame=\n\nitem=a\n' })
    expect(answerOf('\n').kind).toBe('nothing')
    expect(answerOf('error=No.\\nReally.\nlink=https://a.example\n')).toEqual({ kind: 'error', text: 'No.\nReally.', link: 'https://a.example' })
  })

  it('replaces the frames before a frame=, and adds any other to them', () => {
    expect(answerOf('frame=\n\nitem=a\n---\nframe=\n\nitem=b\n---\nitem=c\n').text).toBe('frame=\n\nitem=b\n\nitem=c\n')
  })
})

describe('a command', () => {
  it('splits its words as a shell does', () => {
    expect(wordsOf(`route push a\\ b --title "It's \\"new\\"" 'x y'`)).toEqual(['route', 'push', 'a b', '--title', `It's "new"`, 'x y'])
  })

  it('runs one word as an action, moves by route, and does nothing the page has no part for', () => {
    expect(commandOf('refund')).toEqual({ does: 'run', action: 'refund' })
    expect(commandOf('route push order/1 --title "Order 1"')).toEqual({ does: 'push', route: 'order/1', title: 'Order 1', query: undefined, replaces: false })
    expect(commandOf('route back --root')).toEqual({ does: 'back', toRoot: true })
    expect(commandOf('clipboard paste')).toEqual({ does: 'nothing' })
  })
})

describe('a session', () => {
  const passkeys = (secret: number) => ({ make: vi.fn(async () => ({ id: 'new', secret: new Uint8Array(32).fill(secret) })), ask: vi.fn(async () => ({ id: 'old', secret: new Uint8Array(32).fill(secret) })) })

  it('makes one key of one passkey, and another of another', () => {
    const [one, same, other] = [1, 1, 2].map((fill) => keyOf(new Uint8Array(32).fill(fill)).pubkey)
    expect([one === same, one === other]).toEqual([true, false])
  })

  it('asks for the passkey again only for a change made some minutes after it was last used', async () => {
    let now = 0
    const keys = passkeys(1)
    const session = await Session.open(keys, undefined, () => now)
    now = FRESH
    await session.confirm()
    expect(keys.ask).toHaveBeenCalledTimes(1)
    now = FRESH + 1
    await session.confirm()
    expect(keys.ask).toHaveBeenLastCalledWith('old')
    await session.confirm()
    expect(keys.ask).toHaveBeenCalledTimes(2)
  })
})

it('writes a public key as the npub that the server reads back', () => {
  for (let count = 0; count < 20; count++) {
    const { pubkey } = Key.random()
    expect(hexKey(npub(pubkey))).toBe(pubkey)
  }
  expect(npub('3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d')).toBe('npub180cvv07tjdrrgpa0j7j7tmnyl2yr6yr7l8j4s3evf6u64th6gkwsyjh6w6')
})

it('writes a call so that no value adds a line', () => {
  expect(bodyOf('go', { 'openspot.item': 'a\narg=other', tag: ['x', 'y\\'] })).toBe('arg=go\ninput.openspot.item=a\\narg=other\ninput.tag=x\ninput.tag=y\\\\\n')
})

it('counts down to the time a part names', () => {
  expect([left(222_000, 0), left(3_822_000, 0), left(0, 5)]).toEqual(['3:42', '1:03:42', '0:00'])
  expect(counted('frame=\n\ntext=t\nuntil=1970-01-01T00:03:42Z\n', 0)).toBe('frame=\n\ntext=t\nuntil=1970-01-01T00:03:42Z\nvalue=3:42\n')
})

it('lists the titled actions of a spot with no sheet, less one that needs an input', () => {
  const toml = new SpotToml('title = "Water"\n[on]\n"openspot.sheet.text" = true\n[actions.drink]\ntitle = "Drink"\n[actions.fill]\ntitle = "Fill"\ninputs.size = { type = "number", required = true }\n[actions]\nhidden = {}\n'.replace('[actions]\nhidden = {}\n', '[actions.hidden]\n'))
  expect(toml.hears).toEqual(['openspot.sheet.text'])
  expect(actionsSheet(toml).tree.rows.map(({ block }) => block.fields)).toEqual([[{ key: 'item', value: 'drink' }, { key: 'title', value: 'Drink' }, { key: 'action', value: 'drink' }]])
})
