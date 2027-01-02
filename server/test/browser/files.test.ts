import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { type Browser, chromium, type Page, webkit } from 'playwright'
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'
import { BucketRules } from '../../src/files/bucket-rules.ts'
import type { Bucket } from '../../src/files/bucket.ts'
import type { SentFile } from '../../src/files/upload.ts'
import { server } from '../../src/server.ts'
import { person, request } from '../../src/testing/person.ts'
import type { Handlers } from '../../src/spots/spot.ts'
import { drop, hasStorage, newBucket } from '../files/storage.ts'
import { rested } from './rested.ts'
import { Site } from './site.ts'

const TOML = 'title = "Orders"\n[actions.attach]\ntitle = "Attach"\nclose = false\n'

/** Attaches files to an order, one receipt and any number of photos. */
const handlers: Handlers = {
  show: async (_, { files }) => [{ frame: '', title: 'Orders' }, ...(await files?.receipts.list() ?? []).map(({ path, size }) => ({ item: path, title: path, detail: String(size) })), { item: 'attach', title: 'Attach', action: 'attach' }],
  attach: async ({ note, receipt, photos = [] }, { files }) => {
    if (note === undefined) return [{ form: 'attach', title: 'Attach' }, { field: 'note', title: 'Note' }, { field: 'receipt', title: 'Receipt', type: 'file', required: true }, { field: 'photos', title: 'Photos', type: '[file]' }]
    for (const file of [receipt, ...(photos as SentFile[])] as SentFile[]) await files?.receipts.keep(file, `${note}/${file.name}`)
    return undefined
  },
}

/** Saves a picture of `page` at `path`, once nothing on it moves. */
async function settledShot(page: Page, path: string): Promise<void> {
  await rested(page)
  await page.waitForTimeout(500)
  await page.screenshot({ path })
}

const text = (name: string, words: string) => ({ name, mimeType: 'text/plain', buffer: Buffer.from(words) })

describe.skipIf(!hasStorage).each([['Chromium', chromium], ['WebKit', webkit]] as const)('a form that takes files, in %s', (_, type) => {
  const alice = person()
  const env: Record<string, unknown> = { ACCOUNTS: { idFromName: (id: string) => id, get: () => ({ holds: async () => true, takes: async () => true }) } }
  const site = new Site(env)
  const temp = mkdtempSync(join(tmpdir(), 'openspot-browser-files-'))
  let bucket: Bucket
  let browser: Browser
  let page: Page

  beforeAll(async () => {
    const made = await newBucket()
    bucket = made.bucket
    env.RECEIPTS = made.address
    const inputs = { attach: { note: { type: 'text' }, receipt: { type: 'file' }, photos: { type: '[file]' } } }
    const real = server({ config: { members: { alice: alice.events[0].id }, roles: { member: { members: ['alice'], can: ['orders'] } }, settings: {}, files: { receipts: 'RECEIPTS' } }, served: { orders: { handlers, inputs, settings: {}, bindings: {}, files: { receipts: 'receipts' }, toml: TOML, title: 'Orders' } } })
    site.worker = { ...real, fetch: async (asked, given) => (new URL(asked.url).pathname.startsWith('/spots') ? real.fetch(request(asked.method, asked.url, asked.method === 'GET' ? null : await asked.text(), alice), given) : real.fetch(asked, given)) }
    await site.open()
    await new BucketRules(bucket).add(site.origin)
    browser = await type.launch()
  })
  beforeEach(async () => {
    await page?.close()
    page = await browser.newPage({ viewport: { width: 700, height: 600 } })
    page.setDefaultTimeout(8_000)
    await page.goto(`${site.origin}/#/orders`)
    await page.getByRole('button', { name: 'Attach', exact: true }).click()
    await page.getByLabel('Note').waitFor()
  })
  afterAll(async () => {
    await browser?.close()
    site.close()
    rmSync(temp, { recursive: true, force: true })
    await drop(bucket)
  })
  const save = () => page.locator('.w-form [type=submit]').click()
  const kept = async (folder: string) => (await bucket.list(folder)).map(({ path, size }) => [path, size])

  it('sends each file by itself, and the form then gives them to the action', async () => {
    await page.getByLabel('Note').fill('one')
    await page.getByLabel('Receipt').setInputFiles(text('first.txt', 'gone'))
    await page.getByText('4 bytes').waitFor()
    await page.getByLabel('Receipt').setInputFiles(text('receipt é.txt', 'paid'))
    await page.locator('.w-sheet').getByLabel('Photos').setInputFiles([text('a.txt', 'a'), text('b.txt', 'bb')])
    await page.locator('.w-sheet').getByLabel('Photos').setInputFiles(text('c.txt', 'ccc'))
    await page.getByRole('button', { name: 'Remove b.txt' }).click()
    await page.getByText('3 bytes').waitFor()
    if (process.env.SHOTS) await settledShot(page, `.temp/files-${type.name()}.png`)
    await save()
    await page.getByText('one/receipt é.txt').waitFor()
    expect(await kept('one/')).toEqual([['one/a.txt', 1], ['one/c.txt', 3], ['one/receipt é.txt', 4]])
  })

  it('takes a file that is dropped on the form', async () => {
    const data = await page.evaluateHandle(() => {
      const { DataTransfer, File } = globalThis as unknown as { DataTransfer: new () => { items: { add: (file: object) => void } }; File: new (parts: string[], name: string) => object }
      const given = new DataTransfer()
      given.items.add(new File(['dropped'], 'dropped.txt'))
      return given
    })
    await page.getByLabel('Note').dispatchEvent('drop', { dataTransfer: data })
    await page.getByText('dropped.txt').waitFor()
    await page.getByText('7 bytes').waitFor()
  })

  it('waits for a large file when the form is sent early, and says how far it is', async () => {
    const large = join(temp, 'large.bin')
    writeFileSync(large, Buffer.alloc(100_000_000))
    await page.getByLabel('Note').fill('large')
    await page.getByLabel('Receipt').setInputFiles(large)
    await page.getByText(/\d+% of 100 MB/).waitFor()
    await save()
    await page.getByText('large/large.bin').waitFor()
    expect(await kept('large/')).toEqual([['large/large.bin', 100_000_000]])
  })

  it('says why a file was not sent, and sends it again', async () => {
    const isStorage = (url: URL) => url.origin === bucket.address.origin
    await page.route(isStorage, (route) => route.abort())
    await page.getByLabel('Note').fill('again')
    await page.getByLabel('Receipt').setInputFiles(text('again.txt', 'again'))
    await page.getByText('It was not sent.').waitFor()
    await rested(page)
    if (process.env.SHOTS) await settledShot(page, `.temp/files-failed-${type.name()}.png`)
    await save()
    await page.getByText('again.txt was not sent. Try again, or remove it.').waitFor()
    await page.unroute(isStorage)
    await page.getByRole('button', { name: 'Try again' }).click()
    await page.getByText('5 bytes').waitFor()
    await save()
    await page.getByText('again/again.txt').waitFor()
  })

  it('asks for a file that it needs at once, also while another one is on its way', async () => {
    await page.route((url) => url.origin === bucket.address.origin, () => {})
    await page.locator('.w-sheet').getByLabel('Photos').setInputFiles(text('stuck.txt', 'stuck'))
    await page.getByText('0% of 5 bytes').waitFor()
    await save()
    await page.getByText('Receipt: Choose a file.').waitFor()
  })
})
