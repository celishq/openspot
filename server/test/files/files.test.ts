import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import type { Bucket } from '../../src/files/bucket.ts'
import { membersOf, type Person, person } from '../../src/testing/person.ts'
import { CloudflareHouse } from '../houses/cloudflare-house.ts'
import type { House } from '../houses/house.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'
import { request } from '../../src/testing/person.ts'
import { drop, hasStorage, newBucket } from './storage.ts'

const team = fileURLToPath(new URL('fixture/team', import.meta.url))
const [alice, victor] = [person(), person()]
const TOML = `${membersOf({ alice, victor })}[roles.member]\nmembers = ["alice"]\n`

type Link = { url: string; headers: Record<string, string>; file: string }

describe.skipIf(!hasStorage).each([['Cloudflare', CloudflareHouse], ['a machine of your own', SelfHostedHouse]] as const)('the files of a spot, on %s', (_, Runtime) => {
  let house: House
  let bucket: Bucket

  beforeAll(async () => {
    const made = await newBucket()
    bucket = made.bucket
    house = new Runtime(team, { RECEIPTS: made.address })
    await house.start(TOML)
  })
  afterAll(async () => {
    await house?.stop()
    await drop(bucket)
  })

  /** What the server answers `who` that asks for a link. */
  const asked = async (who: Person | undefined, name: string, size: number, more = 'arg=attach\ninput=receipt\ntype=application/pdf\n') => {
    const origin = house instanceof SelfHostedHouse ? house.origin : 'http://localhost:8792'
    const signed = request('POST', `${origin}/spots/orders/files`, `${more}name=${name}\nsize=${size}\n`, who)
    const answer = await house.call('/spots/orders/files', { method: 'POST', headers: Object.fromEntries(signed.headers), body: await signed.text() })
    return { status: answer.status, said: JSON.parse(await answer.text()) as Link & { error?: string } }
  }
  const sent = async (name: string, text: string, more?: string) => {
    const { said: { url, headers, file } } = await asked(alice, name, text.length, more)
    expect((await fetch(url, { method: 'PUT', headers, body: text })).status).toBe(200)
    return file
  }
  const run = async (...lines: string[]) => (await house.run('orders', alice, ...lines))[1]

  it('keeps a file that a person sent, and gives a link that downloads it', async () => {
    const file = await sent("Ann's résumé (1).pdf", 'a receipt')
    const kept = await run('arg=attach', 'input.order=42', `input.receipt=${file}`)
    expect(kept).toContain("item=orders/42/Ann's résumé (1).pdf\ntitle=Ann's résumé (1).pdf\ndetail=9 application/pdf\n")
    const saved = await fetch(/^url=(.*)$/m.exec(kept)?.[1] ?? '')
    expect([await saved.text(), saved.headers.get('content-type'), saved.headers.get('content-disposition')]).toEqual(['a receipt', 'application/pdf', "attachment; filename*=UTF-8''Ann%27s%20r%C3%A9sum%C3%A9%20%281%29.pdf"])
  })

  it('reads the files of a list, and writes, lists and deletes its own, with none that nobody kept', async () => {
    const more = 'arg=import\ninput=sheets\ntype=text/csv\n'
    const files = [await sent('a.csv', 'one\ntwo\n', more), await sent('b.csv', 'three\n', more)]
    expect((await run('arg=import', ...files.map((file) => `input.sheets=${file}`))).match(/^item=.*$/gm)).toEqual(['item=one', 'item=two', 'item=three'])
    expect(await run('arg=report')).toContain('item=reports/today.csv\ntitle=reports/today.csv\ndetail=4\n')
    expect(await run('arg=show')).not.toContain('~uploads')
    await run('arg=remove', 'input.path=reports/today.csv')
    expect(await run('arg=show')).not.toContain('today')
  })

  it('takes only the file that the link is for', async () => {
    const { said: { url, headers } } = await asked(alice, 'a.pdf', 5)
    expect((await fetch(url, { method: 'PUT', headers, body: 'longer' })).status).toBe(403)
    expect((await fetch(url, { method: 'PUT', headers: { 'content-type': 'text/html' }, body: 'hello' })).status).toBe(403)
    expect((await fetch(url.replace(/orders\/[0-9a-f]/, 'orders/x'), { method: 'PUT', headers, body: 'hello' })).status).toBe(403)
  })

  it('gives a link to nobody else, and none for what the action does not take', async () => {
    expect((await asked(undefined, 'a.pdf', 5)).said.error).toBe('Only a member of this server can send a file. Sign in first.')
    expect((await asked(victor, 'a.csv', 5, 'arg=import\ninput=sheets\n')).status).toBe(403)
    expect((await asked(alice, 'a.pdf', 5, 'arg=attach\ninput=order\n')).said.error).toBe('attach of orders takes no file as order.')
    expect((await asked(alice, 'a.pdf', 6 * 1024 ** 3)).status).toBe(413)
  })

  it('refuses a path, an upload that never came, and a path out of its files', async () => {
    const attach = (receipt: string) => house.run('orders', alice, 'arg=attach', 'input.order=42', `input.receipt=${receipt}`)
    expect(await attach('/etc/passwd')).toEqual([400, '{"error":"receipt must be a file that was sent to this server."}'])
    expect(await attach(`upload:${crypto.randomUUID()}/a.pdf`)).toEqual([400, '{"error":"a.pdf isn\'t there any more. Add it again."}'])
    for (const path of ['../x', '~uploads/orders/x', '/x']) expect(await run('arg=remove', `input.path=${path}`)).toContain(`error=env.files.receipts takes no path such as ${path}.`)
  })
})
