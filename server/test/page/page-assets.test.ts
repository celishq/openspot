import { expect, it } from 'vitest'
import { server } from '../../src/server.ts'

const worker = server({ config: { members: {}, roles: {}, settings: {} }, served: {} })
const get = (path: string, method = 'GET') => worker.fetch(new Request(`http://localhost${path}`, { method }), {} as never)

it('serves the page and its files, which load nothing from elsewhere and which no page may frame', async () => {
  const html = await get('/')
  expect([html.status, html.headers.get('content-type')]).toEqual([200, 'text/html; charset=utf-8'])
  expect(html.headers.get('content-security-policy')).toMatch(/script-src 'self';.*connect-src 'self';.*frame-ancestors 'none'/)
  const files = [...(await html.text()).matchAll(/(?:src|href)="(\/[^"]+)"/g)].map(([, path]) => path)
  expect(files).toEqual(['/page.css', '/page.js'])
  for (const path of files) expect((await get(path)).status).toBe(200)
  expect([(await get('/', 'POST')).status, (await get('/page.map')).status]).toEqual([404, 404])
})

it('sends a file again only when it changed since the browser kept it', async () => {
  const seen = (tag: string) => worker.fetch(new Request('http://localhost/page.js', { headers: { 'if-none-match': tag } }), {} as never)
  const tag = (await get('/page.js')).headers.get('etag') ?? ''
  expect(tag).toMatch(/^"[0-9a-f]{16}"$/)
  for (const same of [tag, `W/${tag}`, `"older", W/${tag}`]) {
    const answer = await seen(same)
    expect([answer.status, await answer.text(), answer.headers.get('etag')]).toEqual([304, '', tag])
  }
  expect((await seen('"older"')).status).toBe(200)
})

it('lets the page send files to the storage of each bucket, and changes its tag with it', async () => {
  const own = server({ config: { members: {}, roles: {}, settings: {}, files: { receipts: 'RECEIPTS', copy: 'RECEIPTS', gone: 'GONE' } }, served: {} })
  const answer = await own.fetch(new Request('http://localhost/'), { RECEIPTS: 'https://key:secret@s3.example.com/receipts' } as never)
  expect(answer.headers.get('content-security-policy')).toContain("connect-src 'self' https://s3.example.com; ")
  const tag = answer.headers.get('etag') ?? ''
  expect(tag).toMatch(/^"[!#-~]+"$/)
  expect([tag.includes('secret'), tag === (await get('/')).headers.get('etag')]).toEqual([false, false])
  expect((await own.fetch(new Request('http://localhost/', { headers: { 'if-none-match': tag } }), { RECEIPTS: 'https://key:secret@s3.example.com/receipts' } as never)).status).toBe(304)
})
