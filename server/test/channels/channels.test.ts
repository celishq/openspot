import { env, runDurableObjectAlarm, runInDurableObject, SELF } from 'cloudflare:test'
import { addressOf } from '../../src/nostr/address.ts'
import { Key } from '../../src/nostr/key.ts'
import { DELETION } from '../../src/nostr/kinds.ts'
import { describe, expect, it } from 'vitest'
import type { Inbox } from '../../src/channels/inbox.ts'
import { Mac } from './mac.ts'

const call = (path: string, method = 'GET', body?: string, headers = {}) => SELF.fetch(`https://api.openspot.sh/channels/${path}`, { method, body, headers })
const seen = async (response: Response | Promise<Response>): Promise<[number, string]> => [(await response).status, await (await response).text()]
const inbox = (mac: Mac) => env.INBOXES.get(env.INBOXES.idFromName(mac.key.pubkey)) as DurableObjectStub<Inbox>
const rows = (mac: Mac) => runInDurableObject(inbox(mac), (_, state) => state.storage.sql.exec('SELECT * FROM messages').toArray())
const isDue = (mac: Mac) => runInDurableObject(inbox(mac), (_, state) => state.storage.sql.exec('UPDATE messages SET due = 1') && undefined)

async function sent(mac: Mac, text: string, query = ''): Promise<string> {
  const [status, lines] = await seen(call(`${mac.address}${query}`, 'POST', text))
  expect(lines).toMatch(/^receipt=[a-z0-9]{52}\n/)
  expect(status).toBe(query ? 202 : 200)
  return lines.slice('receipt='.length, 'receipt='.length + 52)
}

describe('a channel', () => {
  it('takes any text and gives it at once to its Mac alone', async () => {
    const mac = await Mac.listening()
    await sent(mac, 'Your code is 482913\nНе показывайте его 🎁')
    const { gift, message } = await mac.message('Your code is 482913\nНе показывайте его 🎁')
    expect(message.tags).toEqual([['p', mac.key.pubkey]])
    expect(gift.pubkey).not.toBe(message.pubkey)
    const other = await Mac.connected(Key.random(), mac.key.pubkey)
    expect(await other.listen()).toEqual(['CLOSED', 'gifts', 'restricted: the channel is of another key'])
    expect((await other.publish(DELETION, [['e', gift.id]]))[0]).toBe(false)
  })

  it('keeps nothing readable, holds a text for a Mac that is away, and drops it once the Mac has it', async () => {
    const mac = await Mac.connected()
    await mac.card(600)
    const receipt = await sent(mac, 'Your code is 482913')
    const [row] = await rows(mac)
    expect(JSON.stringify(row)).not.toMatch(/482913|Your code/)
    expect(JSON.stringify(row)).not.toContain(receipt)
    await mac.listen()
    const { gift } = await mac.message('Your code is 482913')
    expect(await mac.drop(gift)).toEqual([true, ''])
    expect((await rows(mac))[0].gift).toBeNull()
  })

  it('is there only once its key sent a card, and is gone with all it holds once the key asks to vanish', async () => {
    const mac = await Mac.connected()
    expect((await call(mac.address, 'POST', 'Hello')).status).toBe(404)
    expect(await mac.listen()).toEqual(['CLOSED', 'gifts', 'error: there is no channel; send its card first'])
    await mac.card(600)
    const waiting = call(`${mac.address}?wait`, 'POST', 'Hello')
    await until(async () => (await rows(mac)).length === 1)
    expect(await mac.vanish()).toEqual([true, ''])
    expect((await waiting).status).toBe(404)
    expect((await call(mac.address, 'POST', 'Hello')).status).toBe(404)
  })

  it('stores nothing for an address that no Mac made', async () => {
    const stranger = Key.random()
    expect((await call(addressOf(stranger.pubkey), 'POST', 'Hello')).status).toBe(404)
    const stub = env.INBOXES.get(env.INBOXES.idFromName(stranger.pubkey))
    expect(await runInDurableObject(stub, (_, state) => state.storage.sql.exec("SELECT name FROM sqlite_master WHERE name NOT LIKE '\\_%' ESCAPE '\\'").toArray())).toEqual([])
  })

  it('refuses a card with no time to keep, and a sixth new channel in a minute from one IP', async () => {
    const mac = await Mac.connected()
    expect((await mac.card(5))[0]).toBe(false)
    const cards = []
    for (let count = 0; count < 6; count++) cards.push((await (await Mac.connected(Key.random(), undefined, 'one')).card(600))[0])
    expect(cards).toEqual([true, true, true, true, true, false])
  })
})

describe('a message', () => {
  it('answers 404 for a receipt that is no key', async () => {
    const mac = await Mac.listening()
    for (const receipt of ['y'.repeat(52), 'nothing']) {
      expect((await call(`${mac.address}/${receipt}`)).status).toBe(404)
    }
  })

  it('waits for its answer, which only its receipt opens, as often as it asks', async () => {
    const mac = await Mac.listening()
    const held = seen(call(`${mac.address}?wait`, 'POST', 'Deploy?'))
    const deploy = await mac.message('Deploy?')
    expect(deploy.message.tags.some(([name]) => name === 'wait')).toBe(true)
    expect(await mac.answer(deploy, 'button=approve\n')).toEqual([true, ''])
    expect(await held).toEqual([200, 'button=approve\n'])
    expect(await mac.answer(deploy, 'button=reject\n')).toEqual([false, 'blocked: answered'])
    const receipt = await sent(mac, 'Later?', '?wait')
    await mac.answer(await mac.message('Later?'), 'button=reject\nwhy=482913\n')
    expect(JSON.stringify(await rows(mac))).not.toContain('482913')
    const wrong = addressOf(Key.random().secretHex)
    expect((await call(`${mac.address}/${wrong}`)).status).toBe(404)
    expect(await (await call(`${mac.address}/${receipt}`, 'GET', undefined, { accept: 'application/json' })).json()).toEqual({ button: 'reject', why: '482913' })
    expect(await seen(call(`${mac.address}/${receipt}`))).toEqual([200, 'button=reject\nwhy=482913\n'])
  })

  it('takes the same answer again, and no other', async () => {
    const mac = await Mac.listening()
    const receipt = await sent(mac, 'Deploy?')
    const answer = mac.answerTo(await mac.message('Deploy?'), 'ok')
    expect(await mac.send(answer)).toEqual([true, ''])
    mac.frames.length = 0
    expect(await mac.send(answer)).toEqual([true, 'duplicate: the message has this answer'])
    expect(await seen(call(`${mac.address}/${receipt}`))).toEqual([200, 'ok'])
  })

  it('changes in place, and an answer to its old words is refused', async () => {
    const mac = await Mac.listening()
    const receipt = await sent(mac, 'Building')
    const old = await mac.message('Building')
    expect(await seen(call(`${mac.address}/${receipt}`, 'PUT', 'Built'))).toEqual([200, `receipt=${receipt}\n`])
    const fresh = await mac.message('Built')
    expect(fresh.message.pubkey).toBe(old.message.pubkey)
    expect(await mac.answer(old, 'ok')).toEqual([false, 'blocked: changed'])
    expect(await mac.answer(fresh, 'ok')).toEqual([true, ''])
    expect((await call(`${mac.address}/${receipt}`, 'PUT', 'Again')).status).toBe(409)
    expect((await call(`${mac.address}/${receipt}`, 'DELETE')).status).toBe(409)
    expect((await call(`${mac.address}/${addressOf(Key.random().secretHex)}`, 'PUT', 'New')).status).toBe(404)
  })

  it('is taken back: the Mac hears it, each waiting call gets closed, and a late answer is refused', async () => {
    const mac = await Mac.listening()
    const receipt = await sent(mac, 'Deploy?', '?wait')
    const deploy = await mac.message('Deploy?')
    const held = seen(call(`${mac.address}/${receipt}`))
    await until(async () => (await rows(mac))[0].waits === 1)
    expect(await seen(call(`${mac.address}/${receipt}`, 'DELETE'))).toEqual([200, ''])
    expect(await held).toEqual([200, 'status=closed\n'])
    const { message } = await mac.message('')
    expect(message).toMatchObject({ kind: DELETION, pubkey: deploy.message.pubkey })
    expect(await mac.answer(deploy, 'ok')).toEqual([false, 'blocked: removed'])
    expect(await seen(call(`${mac.address}/${receipt}`))).toEqual([200, 'status=closed\n'])
  })

  it('takes an answer after the time that its gift is kept, and tells how long its sender waits', async () => {
    const mac = await Mac.connected()
    await mac.card(60)
    await sent(mac, 'Later?')
    await sent(mac, 'Deploy?', '?wait=2h')
    const [tells, asks] = await rows(mac)
    expect([tells, asks].map((row) => Math.ceil((Number(row.gift_due) - Date.now()) / 60_000))).toEqual([1, 1])
    expect([tells, asks].map((row) => Math.round((Number(row.due) - Date.now()) / 3_600_000))).toEqual([24, 2])
    await mac.listen()
    const later = await mac.message('Later?')
    await runInDurableObject(inbox(mac), (_, state) => state.storage.sql.exec('UPDATE messages SET gift_due = 1') && undefined)
    await runDurableObjectAlarm(inbox(mac))
    expect((await rows(mac)).map((row) => row.gift)).toEqual([null, null])
    expect(await mac.answer(later, 'ok')).toEqual([true, ''])
  })

  it('keeps the wait of its sender when it changes without one', async () => {
    const mac = await Mac.listening()
    const receipt = await sent(mac, 'Deploy?', '?wait=30m')
    const waitOf = async (text: string) => (await mac.message(text)).message.tags.find(([name]) => name === 'wait')
    const wait = await waitOf('Deploy?')
    expect(wait).toBeDefined()
    await call(`${mac.address}/${receipt}`, 'PUT', 'Built')
    expect(await waitOf('Built')).toEqual(wait)
  })

  it('ends at its due time: a waited one says so, and one that only tells leaves', async () => {
    const mac = await Mac.listening()
    await sent(mac, 'Built')
    const receipt = await sent(mac, 'Deploy?', '?wait=10m')
    const [, ask] = await rows(mac)
    expect(Number(ask.due) - Date.now()).toBeLessThanOrEqual(600_000)
    await isDue(mac)
    await runDurableObjectAlarm(inbox(mac))
    expect(await seen(call(`${mac.address}/${receipt}`))).toEqual([200, 'status=timeout\n'])
    expect(await mac.answer(await mac.message('Deploy?'), 'ok')).toEqual([false, 'blocked: timeout'])
    expect(await rows(mac)).toHaveLength(1)
  })

  it('takes 256 KB, and refuses more, none, a bad time and too many in a minute', async () => {
    const mac = await Mac.listening()
    const large = 'a'.repeat(262_144)
    await sent(mac, large)
    await mac.message(large)
    expect((await call(mac.address, 'POST', `${large}a`)).status).toBe(413)
    expect((await call(mac.address, 'POST', ' \n')).status).toBe(400)
    expect((await call(`${mac.address}?wait=soon`, 'POST', 'Hello')).status).toBe(400)
    const statuses: number[] = []
    for (let count = 0; count < 61 && !statuses.includes(429); count++) statuses.push((await call(mac.address, 'POST', 'Hello')).status)
    expect(statuses).toContain(429)
  })

  it('is refused once 50 wait for a Mac that is away', async () => {
    const mac = await Mac.connected()
    await mac.card(600)
    await sent(mac, 'First')
    await runInDurableObject(inbox(mac), (_, state) => {
      for (let count = 1; count < 50; count++) state.storage.sql.exec("INSERT INTO messages SELECT ?, gift, version, waits, due, gift_due, answer, state FROM messages LIMIT 1", `r${count}`)
    })
    expect((await call(mac.address, 'POST', 'Hello')).status).toBe(429)
  })
})

async function until(fact: () => Promise<boolean>): Promise<void> {
  const end = Date.now() + 10_000
  while (!(await fact())) {
    if (Date.now() > end) throw new Error('Timed out.')
    await new Promise((resolve) => setTimeout(resolve, 10))
  }
}
